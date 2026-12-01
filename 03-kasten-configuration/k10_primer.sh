#!/usr/bin/env bash

# COLOR CONSTANTS
GREEN='\033[0;32m'
LIGHT_BLUE='\033[1;34m'
RED='\033[0;31m'
NC='\033[0m'

readonly -a REQUIRED_TOOLS=(
    kubectl
    helm
    jq
    cat
    base64
    tr
)

MIN_HELM_VERSION="3.18.0"
# minimal K10 version that supports the oldest K8S version from https://docs.kasten.io/latest/operating/support.html?highlight=support#supported-kubernetes-versions
MIN_K10_VERSION="7.5.0"

CSI_CHECKER="csi"
BM_CHECKER="blockmount"
CONFIG_YAML_OPT="config-yaml"
DEFAULT_RUN_AS_USER="1000"

print_heading() {
    printf "${LIGHT_BLUE}$1${NC}\n"
}

print_error(){
    printf "${RED}$1${NC}\n"
}

print_success(){
    printf "${GREEN}$1${NC}\n"
}

usage() {
  common_opts="[-i image] [-d secret] [-n namespace]"
  echo -e "This script orchestrates the execution of the K10Primer image as a Job within the Kubernetes cluster.\n"
  echo -e "Usage:"
  echo -e "  # Run the fundamental K10Primer tool to ensure the cluster's compatibility with K10."
  echo -e "  $0 $common_opts\n"
  echo -e "  # Execute a specific checker tool using the K10Primer image (specify checker options via flags)."
  echo -e "  $0 CHECKER -s storageclass [-u runasuser] $common_opts\n"
  echo -e "  # Execute a specific checker tool using the K10Primer image (specify checker options via a YAML file)."
  echo -e "  $0 CHECKER -f filepath $common_opts\n"
  echo -e "  # Generate a YAML configuration file template for running a specific checker tool."
  echo -e "  $0 CHECKER $CONFIG_YAML_OPT $common_opts\n"
  echo -e "Where CHECKER is one of:"
  echo -e "    $CSI_CHECKER - Execute the CSI snapshot/restore checker."
  echo -e "    $BM_CHECKER - Verify K10 support for block volumes of a specified storage class.\n"
  echo -e "Flags:"
  echo -e "    -s Specify the storage class to use when running a checker."
  echo -e "    -u Set the user ID for the checker pods (default $DEFAULT_RUN_AS_USER)."
  echo -e "    -f Provide a YAML configuration file with custom checker options. This will override the '-s' and '-u' options."
  echo -e "       To get sample YAML content, run the script with the \"$CONFIG_YAML_OPT\" option as mentioned above."
  echo -e "    -i Specify the K10Primer image."
  echo -e "    -k Specify the KanisterTools image."
  echo -e "    -d Provide the Docker config secret name to enable pulling Docker images from a private repository."
  echo -e "    -n Specify the Kubernetes namespace in which the job will run."
}

getopts_checker() {
  while getopts "s:u:f:i:k:d:n:h" opt;
  do
    case "$opt" in
      s) storageclass="$OPTARG" ;;
      u) runasuser="$OPTARG" ;;
      f) configfile="$OPTARG" ;;
      i) image="$OPTARG" ;;
      k) kanisterToolsImage="$OPTARG" ;;
      d) secretName="$OPTARG" ;;
      n) namespace="$OPTARG" ;;
      h)
        usage
        exit 0
        ;;
      ?)
        echo -e "Invalid option: -$opt\n"
        usage
        exit 1
        ;;
    esac
  done
}

getopts_common() {
  while getopts "i:n:d:" opt;
  do
    case "$opt" in
      i) image="$OPTARG" ;;
      n) namespace="$OPTARG" ;;
      d) secretName="$OPTARG" ;;
      ?)
        echo -e "Invalid option: -$opt\n"
        usage
        exit 1
        ;;
    esac
  done
}

build_config_yaml() {
  if [ -n "$configfile" ]
  then
    echo "Using the content from '$configfile' as checker parameters"
    configyaml=$(cat "$configfile" | base64 | tr -d '\n')
    return
  fi

  if [ -z "$storageclass" ]; then
    print_error "Storage class is not specified (-s).\n"
    usage
    exit 1
  fi

  if [ -z "$runasuser" ]; then
    echo "Using default user ID ($DEFAULT_RUN_AS_USER)"
    runasuser=$DEFAULT_RUN_AS_USER
  fi

  configyaml=$(cat <<EOF
storage_class: $storageclass
run_as_user: $runasuser
EOF
)
  configyaml=$(echo "$configyaml" | base64 | tr -d '\n')
}

parse_opts() {
  if [ "$1" == "-h" ]; then
    usage
    exit 0
  fi

  # Check if the first argument is not empty and doesn't start with "-"
  if [ -n "$1" ] && [ "${1:0:1}" != "-" ]; then
    checker="$1"
    shift
  fi

  case "$checker" in
    "")
      getopts_common "$@"
      configyaml=""
      command=""
      ;;
    "$CSI_CHECKER" | "$BM_CHECKER")
      if [ "$1" == $CONFIG_YAML_OPT ]; then
        shift
        getopts_common "$@"
        command="storage check $checker config-yaml"
      else
        getopts_checker "$@"
        build_config_yaml
        command="storage check $checker"
      fi
      ;;
    *)
      print_error "Invalid checker name: $checker\n"
      usage
      exit 1
      ;;
  esac
}

init_common_opts() {
  if [ -z "$namespace" ]
  then
     echo "Namespace option not provided, using default namespace";
     namespace=default
  fi

  if [ -z "$secretName" ]
  then
     imagePullSecret=""
  else
     imagePullSecret="imagePullSecrets:
  - name: ${secretName}"
  fi
}

check_tools() {
  print_heading "Checking for tools"
  for tool in "${REQUIRED_TOOLS[@]}"
  do
    if ! command -v "${tool}" > /dev/null 2>&1
    then
      print_error " --> Unable to find ${tool}"
      failed=1
    else
      print_success " --> Found ${tool}"
    fi
  done
}

version_gt_eq() {
  local sorted_version=$(printf '%s\n' "$@" | sort -V | head -n 1)
  if [[ "${sorted_version}" != "$1" || "${sorted_version}" = "$2" ]]; then
    return 0
  fi
  return 1
}

check_kubectl_access() {
  print_heading "Checking access to the Kubernetes context $(kubectl config current-context)"
  if [[ $(kubectl get ns ${namespace}) ]]; then
    print_success " --> Able to access the ${namespace} Kubernetes namespace"
  else
    print_error " --> Unable to access the ${namespace} Kubernetes namespace"
    failed=1
  fi
}

check_helm_repo() {
  print_heading "Checking if the Kasten Helm repo is present"
  # The below shellcheck conflicts with pipefail
  # shellcheck disable=SC2143
  if [[ $(helm repo list | grep charts.kasten.io) ]]; then
    print_success " --> The Kasten Helm repo was found"
  else
    print_error " --> The Kasten Helm repo was not found"
    failed=1
  fi
}

check_helm_version() {
  print_heading "Checking for required Helm version (>= v${MIN_HELM_VERSION})"
  helm_version=$(helm version --template "{{ .Version }}")
  if ! version_gt_eq "${helm_version:1}" "${MIN_HELM_VERSION}"; then
      print_error " --> Installed Helm binary version (${helm_version}) is lower than the minimum acceptable (${MIN_HELM_VERSION})"
      failed=1
  else
      print_success " --> Helm binary version meet the requirements"
  fi
}

check_kanister_tools_image() {
  print_heading "K10 Kanister tools image"
  if [ -z "$kanisterToolsImage" ]
  then
    if version_gt_eq "${helm_version:1}" ${MIN_HELM_VERSION}; then
      k10ver=$(helm search repo kasten/k10 -o yaml | head -1 | awk '{print $3}')
    fi
    if version_gt_eq ${k10ver} ${MIN_K10_VERSION}; then
      kanisterToolsImage=gcr.io/kasten-images/kanister-tools:${k10ver}
    else
      print_error " --> K10 version derived from the Helm repo (${k10ver}) does not meet the minimum requirements (${MIN_K10_VERSION})"
      failed=1
    fi
  fi
  if [[ ${failed} -ne 1 ]]; then
    print_success " --> Using Kanister tools image (${image}) to run test"
  fi
}

check_image() {
  print_heading "K10Primer image"
  if [ -z "$image" ]
  then
    if version_gt_eq "${helm_version:1}" ${MIN_HELM_VERSION}; then
      k10ver=$(helm search repo kasten/k10 -o yaml | head -1 | awk '{print $3}')
    fi
    if version_gt_eq ${k10ver} ${MIN_K10_VERSION}; then
      image=gcr.io/kasten-images/k10tools:${k10ver}
    else
      print_error " --> K10 version derived from the Helm repo (${k10ver}) does not meet the minimum requirements (${MIN_K10_VERSION})"
      failed=1
    fi
  fi
  if [[ ${failed} -ne 1 ]]; then
    print_success " --> Using Image (${image}) to run test"
  fi
}

parse_opts "$@"
init_common_opts

failed=0
helm_version=""
check_tools && check_helm_repo && check_helm_version && check_image && check_kubectl_access && check_kanister_tools_image
if [[ ${failed} != 0 ]]; then
    print_error "Preflight checks failed"
    exit 1
fi

printf "\n"
print_heading "Running K10Primer Job in cluster with command"
print_success "     ./k10tools primer ${command}"
cat > k10primer.yaml << EOF
apiVersion: v1
kind: ServiceAccount
metadata:
  name: k10-primer
  namespace: ${namespace}
${imagePullSecret}
---
kind: ClusterRoleBinding
apiVersion: rbac.authorization.k8s.io/v1
metadata:
  name: k10-primer
subjects:
  - kind: ServiceAccount
    name: k10-primer
    namespace: ${namespace}
roleRef:
  kind: ClusterRole
  name: cluster-admin
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: batch/v1
kind: Job
metadata:
  name: k10primer
  namespace: ${namespace}
spec:
  template:
    spec:
      containers:
      - image: ${image}
        imagePullPolicy: IfNotPresent
        name: k10primer
        command: [ "/bin/bash", "-c", "--" ]
        args: [ "K10_PRIMER_CONFIG_YAML=\$(echo \$K10_PRIMER_CONFIG_YAML_ENCODED | base64 --decode) ./k10tools primer ${command}; sleep 2" ]
        env:
          - name: K10_PRIMER_CONFIG_YAML_ENCODED
            value: ${configyaml}
          - name: POD_NAMESPACE
            valueFrom:
              fieldRef:
                fieldPath: metadata.namespace
          - name: POD_SERVICE_ACCOUNT
            value: k10-primer
          - name: KANISTER_TOOLS
            value: ${kanisterToolsImage}
      restartPolicy: Never
      serviceAccount: k10-primer
  backoffLimit: 4
EOF

kubectl apply -f k10primer.yaml
if [ $? -ne 0 ]; then
  print_error "Failed to launch K10Primer Job in cluster using 'kubectl apply'\n"
  usage
  exit 1
fi

trap "kubectl delete -f k10primer.yaml" EXIT

while :; do
  ready_cond=$(kubectl -n ${namespace} get pods --selector=job-name=k10primer -o 'jsonpath={..status.conditions[?(@.type=="Ready")]}')
  ready_status=$(echo $ready_cond | jq -r .status)
  ready_reason=$(echo $ready_cond | jq -r .reason)
  if [[ $ready_status == "True" || $ready_status == "False" && $ready_reason == "PodCompleted" ]]; then
    break
  fi

  pod=$(kubectl -n ${namespace} get pods --selector=job-name=k10primer --output=jsonpath='{.items[*].metadata.name}')
  phase=$(kubectl -n ${namespace} get pods --selector=job-name=k10primer --output=jsonpath='{..status.phase}')
  if [[ $phase == "Waiting" ]]; then
    wait_reason=$(kubectl -n ${namespace} get pods --selector=job-name=k10primer -o 'jsonpath={..status.containerStatuses[0].state.waiting.reason}')
    echo "Pod $pod is in $phase phase. Reason: $wait_reason"
  else
    echo "Pod $pod is in $phase phase"
  fi
  sleep 1
done
echo "Pod Ready!"
echo "================================================================"
kubectl logs -n ${namespace} --selector=job-name=k10primer --tail=-1 -f
echo "================================================================"

#!/usr/bin/env python3
"""Render the eight portfolio diagrams; optionally embed verified AWS assets from an official ZIP."""
from pathlib import Path
from xml.sax.saxutils import escape
import argparse, base64, io, zipfile
import cairosvg
P=Path(__file__).resolve().parent
parser=argparse.ArgumentParser();parser.add_argument('--aws-icons-zip',type=Path);args=parser.parse_args()
icons={}
if args.aws_icons_zip:
    with zipfile.ZipFile(args.aws_icons_zip) as z:
        for key,needle in {'EKS':'Amazon-Elastic-Kubernetes-Service','S3':'Amazon-Simple-Storage-Service','EC2':'Amazon-EC2','VPC':'Amazon-Virtual-Private-Cloud','IAM':'AWS-Identity-and-Access-Management','EBS':'Amazon-Elastic-Block-Store'}.items():
            names=[n for n in z.namelist() if n.lower().endswith('.svg') and ('arch-'+needle.lower()+'_') in Path(n).name.lower()]
            if not names: names=[n for n in z.namelist() if n.lower().endswith('.svg') and needle.lower() in Path(n).name.lower() and 'arch-' in Path(n).name.lower()]
            if not names: raise SystemExit(f'Official asset not found for {key}; check AWS ZIP version.')
            n=sorted(names,key=lambda n:('64' not in Path(n).name,len(n)))[0]
            raw=z.read(n)
            icons[key]=base64.b64encode(raw).decode();print(key,n)
W,H=1600,900
BG='#080808'; FG='#ffffff'; MUT='#b9b9b9'; LINE='#555555'; PANEL='#151515'; GREEN='#adcfab'
parts=[]
def add(s):parts.append(s)
def txt(x,y,s,size=26,color=FG,weight='400',anchor='start'):
    add(f'<text x="{x}" y="{y}" font-family="DejaVu Sans, sans-serif" font-size="{size}" font-weight="{weight}" fill="{color}" text-anchor="{anchor}">{escape(str(s))}</text>')
def rect(x,y,w,h,fill=PANEL,stroke=LINE,rx=14):add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="2"/>')
def line(x1,y1,x2,y2,arrow=False,dash=False):add(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#dddddd" stroke-width="2.5" {"marker-end=\"url(#arrow)\"" if arrow else ""} {"stroke-dasharray=\"9 8\"" if dash else ""}/>')
def start(n,title,sub):
    parts.clear();add(f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><defs><marker id="arrow" markerWidth="10" markerHeight="10" refX="8" refY="5" orient="auto"><path d="M0 0 L10 5 L0 10 z" fill="#ddd"/></marker></defs><rect width="100%" height="100%" fill="{BG}"/>')
    txt(68,55,f'ENGINEERING CASE STUDY   /   AWS EKS DISASTER RECOVERY   /   {n:02d}',20,MUT,'700');line(68,78,1532,78)
    txt(68,155,title,53,FG,'700');txt(70,203,sub,24,MUT)
    line(68,824,1532,824);txt(68,861,'HAFIZ MOHAMMAD SUNASARA   /   DEC 2026',19,MUT,'700');txt(1532,861,'TERRAFORM  /  EKS  /  KASTEN  /  S3',19,MUT,'400','end')
def node(x,y,w,h,title,sub='',icon=None):
    rect(x,y,w,h); xx=x+20
    if icon and icon in icons:
        add(f'<image x="{x+18}" y="{y+18}" width="60" height="60" xlink:href="data:image/svg+xml;base64,{icons[icon]}"/>');xx=x+94
    txt(xx,y+44,title,26,FG,'700')
    if sub:
        for i,t in enumerate(sub.split('|')):txt(xx,y+78+i*28,t,20,MUT)
def metric(x,y,w,value,label,detail=''):
    rect(x,y,w,155);txt(x+22,y+72,value,52,FG,'700');txt(x+22,y+108,label,22,FG,'700');txt(x+22,y+136,detail,17,MUT)
def save(stem):
    add('</svg>');s='\n'.join(parts);(P/(stem+'.svg')).write_text(s);cairosvg.svg2png(bytestring=s.encode(),write_to=str(P/(stem+'.png')))
start(1,'BUILT. DESTROYED. RECOVERED.','A controlled AWS EKS disaster recovery exercise with byte-level data verification.')
for i,(title,sub) in enumerate([('01  BUILD','Terraform-managed EKS'),('02  DESTROY','61 resources removed'),('03  RECOVER','61 resources recreated')]):node(70+i*500,270,460,140,title,sub,'EKS' if i!=1 else None)
line(530,340,565,340,True);line(1030,340,1065,340,True)
metric(70,480,460,'5 / 5','Test rows recovered','Original and restored exports match');metric(570,480,460,'54m 33s','Observed recovery window','DeleteCluster request to SQL export');metric(1070,480,460,'PASS','SHA256 verification','Four byte-identical files')
txt(70,738,'Infrastructure is replaceable. Data is not.',39,FG,'700');save('01-hero')
start(2,'System architecture','Permanent storage remains independent of the replaceable EKS stack.')
rect(70,245,1000,545,'#0d0d0d','#888');txt(94,280,'RECOVERABLE STACK  /  AWS REGION',24,FG,'700');rect(88,450,964,322,'#0b0b0b','#777',8);txt(102,469,'VPC 10.50.0.0/16  /  PRIVATE WORKLOADS',16,MUT,'700')
node(100,310,440,115,'EKS control plane','Managed Kubernetes 1.35','EKS');node(570,310,470,115,'IAM / OIDC','IRSA for Kasten; Pod Identity for CSI','IAM')
node(100,475,440,125,'Private EC2 workers','2 nodes across 2 AZs','EC2');node(570,475,470,125,'Kasten K10 9.0.12','Backup and catalog recovery');node(100,650,440,110,'PostgreSQL 16','dr-demo / StatefulSet');node(570,650,470,110,'Encrypted EBS gp3','5 GiB PVC / CSI snapshots','EBS')
line(320,425,320,475,True);line(805,425,805,475,True);line(320,600,320,650,True);line(540,705,570,705,True)
rect(1110,245,420,545,'#0d0d0d','#888');txt(1132,282,'PERMANENT / OUTSIDE VPC',21,FG,'700');node(1130,320,380,140,'S3 state','permanent/ and eks/','S3');node(1130,525,380,140,'S3 backups','Application + catalog exports','S3');line(1040,538,1130,590,True);txt(1140,716,'Versioned / SSE-S3',22,MUT);txt(1140,746,'Public access blocked',22,MUT);save('02-architecture')
start(3,'Network topology','Two availability zones; workers use private subnets and a single NAT gateway.')
txt(70,267,'CONTROL PLANE AND MANAGEMENT ACCESS',22,MUT,'700');node(105,280,410,105,'EKS API endpoint','Public /32 + private access','EKS');node(565,280,410,105,'Internet gateway','Attached to recoverable VPC');node(1025,280,470,105,'Management host','Separate VPC / SSH access');rect(70,405,1460,385,'#0d0d0d','#888');txt(95,435,'RECOVERABLE VPC 10.50.0.0/16',22,FG,'700')
for j,(x,az,pub,priv) in enumerate([(105,'AVAILABILITY ZONE A','10.50.1.0/24','10.50.11.0/24'),(810,'AVAILABILITY ZONE B','10.50.2.0/24','10.50.12.0/24')]):
    rect(x,450,685,305,'#101010','#666');txt(x+20,483,az,22,FG,'700');node(x+20,505,645,95,'Public subnet',pub+(' / single NAT' if j==0 else ''));node(x+20,630,645,95,'Private subnet',priv+' / EKS worker','EC2');line(x+342,600,x+342,630,True)
line(770,385,770,405,True);line(810,600,790,600,True,dash=True);save('03-network')
start(4,'Backup and catalog flow','Application data and Kasten catalog are exported to durable S3 storage.')
node(70,275,430,130,'PostgreSQL 16','StatefulSet / 5 GiB PVC');node(585,275,430,130,'EBS CSI snapshot','VolumeSnapshotClass','EBS');node(1100,275,430,130,'S3 backup bucket','Exported snapshot data','S3');line(500,340,585,340,True);line(1015,340,1100,340,True)
node(70,495,430,140,'Kasten K10','Application policy / daily');node(585,495,430,140,'Kasten DR policy','Catalog / hourly');node(1100,495,430,140,'S3 catalog export','Recovery point + metadata','S3');line(500,565,585,565,True);line(1015,565,1100,565,True)
txt(70,730,'Retention: 3 daily  /  4 weekly  /  12 monthly  /  7 yearly',28,FG,'700');txt(70,775,'Snapshot data export was enabled; immutable storage was not configured.',22,MUT);save('04-backup')
start(5,'Controlled disaster','Only the recoverable Terraform stack is destroyed after a successful isolated restore.')
node(70,270,460,160,'01  Preflight','Exported application + catalog|Isolated restore and hash match');node(570,270,460,160,'02  Review','Saved destroy plan|61 resources approved for deletion');node(1070,270,460,160,'03  Destroy','EKS / VPC / managed resources|Verify old cluster is absent');line(530,350,570,350,True);line(1030,350,1070,350,True)
rect(70,490,1460,230,'#101010','#aaa');txt(100,537,'SURVIVING FAILURE DOMAIN',24,MUT,'700');node(100,565,640,120,'S3 Terraform state','Permanent stack remains intact','S3');node(850,565,640,120,'S3 Kasten exports','287 objects / 29.0 MiB observed','S3');txt(70,775,'Boundary: old EBS artifacts were not independently proven deleted.',22,MUT);save('05-disaster')
start(6,'Recovery workflow','Rebuild the platform first; restore catalog and application second.')
steps=[('01  Rebuild EKS','Terraform / 61 recreated','EKS'),('02  Restore access','Kubeconfig / CSI / IRSA','IAM'),('03  Install Kasten','New Helm deployment',None),('04  Recover catalog','Exported S3 snapshot','S3'),('05  Restore app','Target namespace dr-demo',None),('06  Verify and cut over','SQL cmp / new backup',None)]
for i,(t,s,ic) in enumerate(steps):
    x=70+(i%3)*500;y=270+(i//3)*245;node(x,y,460,165,t,s,ic)
    if i%3<2:line(x+460,y+82,x+500,y+82,True)
add('<path d="M1300 435 V475 H300 V515" fill="none" stroke="#ddd" stroke-width="2.5" marker-end="url(#arrow)"/>');txt(70,757,'Never reseed the replacement database before restoring the exported application.',25,MUT);save('06-recovery')
start(7,'Recovery results','Measured from original AWS and database evidence — not a production SLA.')
metric(70,265,460,'61 / 61','Resources recreated','Terraform-managed stack');metric(570,265,460,'5 / 5','Test rows recovered','0 test rows lost');metric(1070,265,460,'PASS','SHA256 / cmp','Four identical exports')
line(160,535,1440,535)
for x,t,s in [(160,'02:23:44','DeleteCluster'),(520,'02:35:18','CreateCluster'),(1440,'03:18:17','SQL export')]:
    add(f'<circle cx="{x}" cy="535" r="9" fill="#fff"/>');txt(x,505,t,30,FG,'700','middle');txt(x,579,s,21,MUT,'400','middle')
txt(70,672,'54m 33s',58,FG,'700');txt(430,672,'DeleteCluster request → recovered SQL export',28,FG);txt(70,741,'Full recorded drill: 1h 3m 58s  /  exact downtime and time-based RPO not measured.',24,MUT);save('07-results')
start(8,'What survived the disaster?','A practical stateful Kubernetes recovery experiment — December 2026.')
txt(70,300,'61 resources destroyed.',56,FG,'700');txt(70,375,'61 resources recreated.',56,FG,'700');txt(70,450,'5 customer records recovered.',56,FG,'700')
metric(70,505,460,'54m 33s','Observed window','Delete request to SQL export');metric(570,505,460,'0 / 5','Test records lost','Not a zero-minute RPO claim');metric(1070,505,460,'PASS','Data integrity','SHA256 and byte comparison')
txt(70,753,'Built. Destroyed. Recovered. Verified.',37,FG,'700');save('08-linkedin')

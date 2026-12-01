# Recovery time and data integrity analysis

All timestamps below are from the original execution evidence. IST is UTC+05:30.

| Event | UTC | IST |
|---|---|---|
| Baseline file mtime | 2026-11-30 23:19:19 | 2026-12-01 04:49:19 |
| Recorded drill start | 2026-12-01 20:44:19 | 2026-12-02 02:14:19 |
| CloudTrail DeleteCluster request | 2026-12-01 20:53:44 | 2026-12-02 02:23:44 |
| CloudTrail CreateCluster request | 2026-12-01 21:05:18 | 2026-12-02 02:35:18 |
| Recovered SQL file mtime | 2026-12-01 21:48:17 | 2026-12-02 03:18:17 |

Sources: `disaster-start.txt`, original `before-disaster.txt` / `after-disaster.txt`, and screenshot `096-cloudtrail-timeline.png`. File mtimes are observed evidence, not application readiness timestamps.

| Window | Duration |
|---|---:|
| Drill start → SQL export | 1h 3m 58s |
| DeleteCluster request → SQL export | 54m 33s |
| DeleteCluster request → CreateCluster request | 11m 34s |
| CreateCluster request → SQL export | 42m 59s |

**RTO:** an objective is a pre-agreed target. Actual downtime starts when the service becomes unavailable and ends when service is restored at an agreed level. Those boundaries were not instrumented; the measured windows are recovery proxies, not a guaranteed RTO or exact downtime.

**RPO:** the application policy was daily, giving a nominal 24-hour scheduled interval if every export completes. The catalog policy was hourly. Time-based RPO was not measured: no continuous write stream or latest committed transaction timestamp was collected. Five static test rows matched across baseline, same-cluster, isolated and new-cluster restores. Zero lost test rows is not proof of zero-minute RPO or comprehensive database recovery.

## Integrity result

All four 151-byte exports have SHA256 `0eab8c3af0de47a6b93044d49c6bff13054f0a57e7cc97b967d6f7b217d7d7df`. `cmp` passes. Five records sum to 585000.00. The query compares the selected table ordered by primary key, not WAL, schema, all tables or transaction history.

Fresh post-recovery backup screenshot shows backup 1m23s, export 28s, parent action 2m03s. These are observed action durations; they are not additive because phase overhead/overlap may differ. For future tests, record application readiness and failure probes plus timestamped synthetic writes to measure actual RTO/RPO.

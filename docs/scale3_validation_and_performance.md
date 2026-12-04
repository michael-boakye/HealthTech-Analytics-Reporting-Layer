# DE04 — 3× Scale Validation and Performance Results

**Project:** HealthTech Analytics Reporting Layer Engagement  
**Test environment:** Isolated PostgreSQL 16.15 scale-test instance  
**Scale-test container:** `healthtech-de04-scale3-postgres`  
**Reporting database:** `healthtech_reporting`  
**Evidence location:** `reporting/evidence/`

## 1. Purpose and test boundaries

This document records the functional validation and SQL performance results obtained against a 3× expanded copy of the supplied clinical dataset.

The scale test was conducted in a separate PostgreSQL instance. The original `healthtech-de04-postgres` environment and its `clinical_source` database were not used as the scale-test target and were not modified by the scale expansion or scale ETL.

The test evaluates:

- Whether the reporting model can be populated from the expanded source.
- Whether source and reporting row counts reconcile.
- Whether orphan billing records remain visible and correctly classified.
- Whether the four required business questions execute successfully.
- How source-query and reporting-query execution times compare at the expanded data volume.

This is a 3× expansion of the supplied operational tables. It is not a claim that the test contains three times the approximate encounter volume stated in the engagement brief.

## 2. Scale-test dataset

The scale-test database was populated from the supplied source data and expanded while preserving the relationships between copied operational records. Identifier offsets were applied so copied records remained distinct. Existing missing references were not converted into valid references by the expansion.

Static reference tables were retained once rather than triplicated.

| Source table | Final row count |
|---|---:|
| billing | 409,836 |
| departments | 33 |
| diagnoses | 766,836 |
| encounters | 416,064 |
| patients | 121,560 |
| procedures | 379,131 |
| providers | 954 |
| specialties | 12 |
| **Total** | **2,094,426** |

The original supplied dataset contained 698,172 rows across these tables. The expanded dataset contains 2,094,426 rows. The total is not exactly three times the original total because the static departments and specialties tables were retained once.

### Relationship-quality observations

The expanded source retained these data-quality conditions:

- Missing patient references: 285.
- Missing provider references: 720.
- Orphan billing records: 933.
- Distinct missing billing encounter IDs: 927.
- Diagnoses with missing encounter references: 0.
- Procedures with missing encounter references: 0.

These conditions were treated as source-data characteristics to preserve and report, not as reasons to silently discard records.

## 3. Scale ETL and reporting reconciliation

A separate scale-test loader, `reporting/etl/load_reporting_scale3.py`, was used. The original `reporting/etl/load_reporting.py` was not changed.

The scale loader connected to the isolated scale-test instance. It used the restricted source-reader role with a read-only, repeatable-read source transaction and the restricted reporting-writer role for the target database.

The loader derived expected row counts and orphan billing expectations from the scale-test source rather than relying on the original dataset's fixed counts.

The reporting schema contained 11 tables. Independently verified row counts after the load were:

| Reporting table | Verified rows |
|---|---:|
| bridge_encounter_diagnosis | 766,836 |
| bridge_encounter_procedure | 379,131 |
| dim_date | 4,746 |
| dim_department | 34 |
| dim_patient | 121,561 |
| dim_provider | 955 |
| dim_specialty | 13 |
| dim_visit_type | 4 |
| fact_billing_line | 409,836 |
| fact_encounter | 416,064 |
| provider_department_history | 954 |

Dimension counts include the applicable unknown member.

### Billing orphan preservation

The billing reconciliation returned:

| Check | Result |
|---|---:|
| Total reporting billing rows | 409,836 |
| Records flagged as orphan billing | 933 |
| Records with missing encounter keys | 933 |
| Correctly preserved and classified orphans | 933 |
| Classification mismatches | 0 |

All 933 orphan billing records remained in the reporting fact table. Their missing encounter relationship was represented explicitly rather than dropping the billing records or assigning them to an unrelated encounter.

The billing reconciliation also confirmed that linked and orphan billing amounts sum to the overall billed and paid amounts.

## 4. Four business-question acceptance results

The original business-question SQL files were executed against the scale-test reporting database. The original Q01–Q04 SQL files were not changed.

### Q01 — Monthly specialty workload

- Monthly specialty and visit-type groups returned: 864.
- Encounters represented in those groups: 416,064.
- Total reporting fact encounters: 416,064.

All reporting fact encounters were represented in the monthly workload groups.

### Q02 — Diagnosis and procedure combinations

The query completed all five analysis sections.

- Encounters with diagnoses: 407,646.
- Encounters with procedures: 253,608.
- Encounters with both: 253,608.
- Distinct encounter-diagnosis-procedure combinations: 705,378.
- Encounters represented in the combinations: 253,608.
- Distinct diagnosis codes: 37.
- Distinct procedure codes: 15.
- Distinct primary diagnosis-procedure pairs: 380,136.

The most frequent diagnosis-procedure pair in both the overall and primary-diagnosis results was `C50.911` with `96413`. The overall pair occurred in 4,704 encounters; the primary-diagnosis pair occurred in 3,801 encounters.

These are observed co-occurrences, not evidence of causation or clinical appropriateness.

### Q03 — 30-day inpatient readmissions

- Total inpatient encounters: 88,410.
- Eligible index encounters: 86,937.
- Index encounters followed by a qualifying readmission within 30 days: 6,861.
- Overall readmission rate: 7.89%.
- Excluded inpatient encounters: 1,473.

The source and reporting benchmark implementations produced matching aggregate eligibility and readmission results.

The higher observed Oncology rate is a signal for further investigation, not proof of poorer care or a causal specialty effect.

### Q04 — Revenue by specialty and month

The first four Q04 sections were executed.

Billing reconciliation:

| Measure | Result |
|---|---:|
| Total billing rows | 409,836 |
| Linked billing rows | 408,903 |
| Orphan billing rows | 933 |
| Distinct missing encounter IDs | 927 |
| Total billed charges | 795,822,621.03 |
| Linked billed charges | 793,914,088.35 |
| Orphan billed charges | 1,908,532.68 |
| Total recorded paid amount | 550,838,797.95 |
| Linked recorded paid amount | 550,838,797.95 |
| Orphan recorded paid amount | 0.00 |

Payment-status groups reconciled to all 409,836 billing records and to the overall billed and paid amounts.

**Q04.5 was deliberately not executed against the scale dataset.** That section contains fixed baseline expectations for the original dataset, including 136,612 billing rows and 311 orphan records. Those expectations are not valid for the expanded dataset. The scale test instead used source-derived counts and a separate dynamic reconciliation query. The original Q04 SQL file was left unchanged.

## 5. Performance benchmark methodology

The scale benchmarks compared the source-side SQL implementations with their reporting-side equivalents.

Each benchmark included one warm-up pass and five measured passes. The reported comparison uses the median measured runtime.

Q03 and Q04 were run with source/reporting execution order alternated between passes. Q01 and Q02 ran source before reporting on each pass. This fixed order can introduce cache and execution-order bias into those comparisons and should be considered when interpreting their results.

The figures are SQL workload timings, not end-to-end ETL refresh times or client-facing application response times.

### Benchmark results

| Business question | Source median | Reporting median | Reporting comparison |
|---|---:|---:|---:|
| Q01 | 1,560.700 ms | 2,746.993 ms | 76.0% slower |
| Q02 | 1,546.737 ms | 1,365.218 ms | 11.7% faster |
| Q03 | 1,172.568 ms | 2,056.949 ms | 75.4% slower |
| Q04 combined workload | 4,925.900 ms | 1,753.041 ms | 64.4% faster |

The Q04 combined result is the median of the five measured per-run workload totals. It is not the sum of the individual query medians.

### Q04 individual query comparisons

| Q04 section | Source median | Reporting median | Reporting comparison |
|---|---:|---:|---:|
| Q4.1 | 3,028.347 ms | 1,073.082 ms | 64.6% faster |
| Q4.2 | 653.127 ms | 126.580 ms | 80.6% faster |
| Q4.3 | 727.072 ms | 386.608 ms | 46.8% faster |
| Q4.4 | 272.811 ms | 290.978 ms | 6.7% slower |

### Interpretation

The reporting model did not outperform the source implementation for every workload.

- Q01 was slower on the reporting model.
- Q02 was modestly faster on the reporting model.
- Q03 was slower on the reporting model, primarily due to preparation of the inpatient lookup data through reporting fact and dimension joins. The classification stage itself was similar to, and slightly faster than, the source implementation.
- Q04 was substantially faster overall on the reporting model, although Q4.4 was slightly slower.

The results therefore demonstrate workload-dependent performance, not universal reporting-layer acceleration. The slower Q01 and Q03 workloads are optimization findings to retain and investigate rather than conceal.

## 6. Evidence files

The following raw scale benchmark logs are retained under `reporting/evidence/`:

| Evidence file | Contents |
|---|---|
| `scale3_q1_benchmark.txt` | Q01 source and reporting benchmark output |
| `scale3_q2_benchmark.txt` | Q02 source and reporting benchmark output |
| `scale3_q3_source_benchmark.txt` | Q03 source benchmark output |
| `scale3_q3_reporting_benchmark.txt` | Q03 reporting benchmark output |
| `scale3_q4_source_benchmark.txt` | Q04 source benchmark output |
| `scale3_q4_reporting_benchmark.txt` | Q04 reporting benchmark output |

The existing baseline evidence files and original business SQL files were retained.

Other supporting scale-test evidence includes the independently executed source and reporting reconciliation checks and the Q01–Q04 execution results recorded during the scale-test session.

## 7. Limitations and follow-up considerations

1. The expanded workload represents three times the supplied operational-table data, not three times every table including static reference data.
2. The scale test contains 416,064 encounters. It does not reach the approximately 500,000-encounter workload estimate in the engagement brief.
3. Q01 and Q02 benchmark execution order was fixed as source followed by reporting. Their results may be affected by cache and order effects.
4. Q01 and Q03 were slower on the reporting implementation. These results should guide targeted query-plan and join-cost investigation.
5. Q04.5's fixed baseline checks were not applicable to the expanded dataset; dynamic reconciliation was used instead.
6. Benchmark timings represent SQL execution workloads in the test environment. They do not measure the full operational refresh pipeline, concurrent user load, or production network latency.
7. Provider department history is based on the observed source snapshot. It must not be interpreted as verified historical department assignment where historical effective dates are unavailable.

## 8. Overall conclusion

The isolated 3× scale test successfully loaded the expanded source into the reporting model, reconciled all 11 reporting tables, preserved and correctly classified all 933 orphan billing records, and executed the four required business-question workloads.

Performance was mixed: Q02 and Q04 were faster on the reporting model, while Q01 and Q03 were slower. These results provide concrete evidence of both reporting-layer strengths and areas requiring further optimization.

The scale-test results do not justify claiming that every reporting query is faster, that all historical provider assignments have been recovered, or that the test proves performance under every production workload. Those distinctions remain important to an accurate engineering assessment.
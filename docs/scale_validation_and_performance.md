# DE04 — Scale Validation and Performance Results

**Project:** HealthTech Analytics Reporting Layer Engagement  
**Test environment:** Isolated PostgreSQL 16.15 scale-test instance  
**Scale-test container:** `healthtech-de04-scale3-postgres`  
**Reporting database:** `healthtech_reporting`  
**Hardware constraint:** 1 CPU, 1 GiB RAM  
**Evidence location:** `reporting/evidence/`

## 1. Purpose and boundaries

This document records functional validation, source-to-reporting reconciliation, business-report execution, and SQL performance comparisons using the corrected scale-test dataset.

The scale workload was generated and tested in a separate PostgreSQL instance. The original baseline environment was not used as the scale-generation target. The clinical source database in the scale instance was accessed by the ETL through a restricted read-only account. Reporting data was loaded into a separate reporting database.

The evaluation covers:

- Controlled expansion of the supplied source dataset to approximately 500,000 encounters.
- Source and reporting row-count reconciliation.
- Preservation and classification of orphan billing records.
- Execution of the four required business questions.
- Source-versus-reporting query performance.
- Data-quality, synthetic-data, and historical-data limitations.

The scale results are controlled performance-test results. They are not evidence of actual clinical growth or production workload behaviour.

## 2. Corrected scale-test dataset

The original source contained 138,688 encounters. The earlier 416,064-encounter test was exactly three times that baseline but did not meet the brief's approximate 500,000-encounter workload.

The scale dataset was therefore corrected to 500,001 encounters, approximately 3.61 times the original encounter count.

The generator duplicated deterministic complete patient histories under newly allocated patient and operational-record identifiers. Patient, encounter, diagnosis, procedure, and billing identifiers were remapped as required. Existing provider, department, and specialty reference identifiers were retained.

| Source table | Final rows |
|---|---:|
| billing | 492,369 |
| departments | 33 |
| diagnoses | 921,999 |
| encounters | 500,001 |
| patients | 145,951 |
| procedures | 455,593 |
| providers | 954 |
| specialties | 12 |
| **Total** | **2,516,912** |

The total above is the sum of the listed source-table counts; the individual table counts are the authoritative reconciliation values.

**Synthetic-data limitation:** copied patient histories retain duplicated demographics and clinical/financial patterns. The expanded data is suitable for controlled query and storage testing, but it must not be interpreted as genuine new patients, clinical activity, or financial activity. The scale results do not establish clinical prevalence or real operational growth.

The generator was tested against a restored temporary source database before execution against the scale source. The final source counts and generated relationship checks were recorded separately.

### Relationship-quality observations

The source contains pre-existing data-quality issues, including:

- 285 encounters with missing patient references.
- 720 encounters with missing provider references.
- 933 billing records with missing encounter references.
- 927 distinct missing billing encounter IDs.
- No missing encounter references among diagnoses or procedures in the generated relationship checks.

The generated relationship checks found zero new broken patient, diagnosis, procedure, or billing references among the newly inserted records. Existing source-quality issues were not silently repaired.

## 3. Reporting load and reconciliation

The corrected scale source was loaded into the separate `healthtech_reporting` database using `reporting/etl/load_reporting_scale_validation.py`.

The loader uses a restricted source-reader account and a read-only, repeatable-read source transaction. It uses a separate reporting-writer account for the target. It performs target preflight checks and source-derived row-count and orphan-billing reconciliation.

The reporting model contains 11 principal tables:

| Reporting table | Verified rows |
|---|---:|
| bridge_encounter_diagnosis | 921,999 |
| bridge_encounter_procedure | 455,593 |
| dim_date | 4,746 |
| dim_department | 34 |
| dim_patient | 145,952 |
| dim_provider | 955 |
| dim_specialty | 13 |
| dim_visit_type | 4 |
| fact_billing_line | 492,369 |
| fact_encounter | 500,001 |
| provider_department_history | 954 |

Dimension counts include the applicable unknown member. The fact, bridge, and history counts reconcile to their source populations, subject to the documented unknown-dimension handling.

### Billing orphan preservation

The reporting fact table retains all source billing records, including records without a valid encounter reference.

| Measure | Result |
|---|---:|
| Total billing rows | 492,369 |
| Linked billing rows | 491,436 |
| Orphan billing rows | 933 |
| Distinct missing encounter IDs | 927 |
| Total billed charges | 958,071,959.33 |
| Linked billed charges | 956,163,426.65 |
| Orphan billed charges | 1,908,532.68 |
| Total recorded paid amount | 663,395,100.80 |
| Linked recorded paid amount | 663,395,100.80 |
| Orphan recorded paid amount | 0.00 |

The dynamic Q04 reconciliation confirmed that record counts, billed charges, and recorded paid amounts reconcile between total, linked, and orphan billing populations.

## 4. Four business-question results

The four required business-question reports were executed against the corrected scale reporting database.

### Q01 — Monthly specialty workload

- Monthly specialty and visit-type groups: 864.
- Encounters represented: 500,001.
- Total reporting fact encounters: 500,001.
- Verified distinct patients: 145,909.
- Encounters with missing patient references: 285.

The report counts verified patients through the patient dimension and reports encounters mapped to the unknown patient member separately. It does not treat missing patient identifiers as verified patients.

The 145,909 verified patients are fewer than the 145,951 source patient rows because some source patient records have no encounter activity in the reporting period.

### Q02 — Diagnosis and procedure combinations

- Encounters with diagnoses: 489,939.
- Encounters with procedures: 304,696.
- Encounters with both: 304,696.
- Distinct encounter-diagnosis-procedure combinations: 847,759.
- Encounters represented in those combinations: 304,696.
- Distinct diagnosis codes: 37.
- Distinct procedure codes: 15.
- Distinct primary diagnosis-procedure pairs: 456,800.

The report uses distinct encounter-level combinations to avoid inflating counts through diagnosis/procedure join fanout. Pair counts represent combinations, not unique encounters; the unique encounter count is reported separately.

Observed co-occurrence is descriptive and does not establish causation or clinical appropriateness.

### Q03 — 30-day inpatient readmissions

- Total inpatient encounters: 106,355.
- Eligible index admissions: 104,581.
- Eligible index admissions followed by a subsequent inpatient admission within 30 days of discharge: 8,259.
- Overall observed rate: 7.90%.
- Excluded inpatient encounters: 1,774.

The measure identifies a subsequent inpatient admission for the same patient after discharge and within 30 days. It is not risk-adjusted and does not distinguish planned from unplanned readmissions or establish that a readmission was avoidable.

The result is descriptive and should not be used alone to judge specialty or provider quality.

### Q04 — Charges and recorded paid amounts by specialty and month

The Q04 report returned 288 monthly specialty rows and 24 monthly orphan-billing summaries.

The billing reconciliation returned 492,369 total billing records, 491,436 linked records, and 933 orphan records. Total billed charges were 958,071,959.33 and total recorded paid amounts were 663,395,100.80.

Payment-status groups reconciled to the billing population:

| Payment status | Records |
|---|---:|
| outstanding | 98,540 |
| paid | 195,431 |
| partially_paid | 100,863 |
| written_off | 97,535 |

The dynamic reconciliation checks returned true for record count, charge amount, and paid amount reconciliation.

The report describes amounts as billed charges and recorded paid amounts. Recorded paid amounts should not automatically be interpreted as recognized revenue or cash collected without accounting definitions and timing rules.

## 5. Performance benchmark methodology

Each benchmark used one warm-up and five measured runs per side. The median of the five measured runs is reported.

Q01 and Q02 use `EXPLAIN ANALYZE` execution times for their equivalent source and reporting query implementations. Their runs executed source before reporting on each pass, so cache and fixed-order effects may influence the comparison.

Q03 and Q04 use `psql` statement timings. Q03 totals the 13 timed statements in each round, including preparation and reporting statements. Q04 totals the four timed statements in each round. Source/reporting execution order alternated between rounds for Q03 and Q04.

These are within-question comparisons. Absolute timings across Q01/Q02 and Q03/Q04 should not be treated as directly equivalent because the timing methods and measured workloads differ. The figures are SQL workload timings, not end-to-end ETL refresh times, application response times, or concurrent-user load tests.

### Corrected benchmark results

| Business question | Source median | Reporting median | Reporting comparison |
|---|---:|---:|---:|
| Q01 — Monthly workload | 2,108.362 ms | 4,155.476 ms | 97.1% slower |
| Q02 — Diagnosis/procedure combinations | 2,415.970 ms | 2,063.265 ms | 14.6% faster |
| Q03 — 30-day readmissions | 1,261.837 ms | 2,148.828 ms | 70.3% slower |
| Q04 — Charges and recorded paid amounts | 4,944.092 ms | 2,045.569 ms | 58.6% faster |

Q03 totals are sums of the 13 measured statement timings per round. Q04 totals are sums of the four measured statement timings per round. Each reported median is calculated from the five per-side round totals, not from individual statement medians.

### Interpretation

The reporting layer's performance is workload-dependent.

- Q01 is slower on the reporting model. Its query joins the encounter fact to several dimensions and the patient dimension before grouping and sorting.
- Q02 is modestly faster on the reporting model for the tested diagnosis/procedure combination workload.
- Q03 is slower on the reporting model for the full measured preparation and reporting script.
- Q04 is substantially faster on the reporting model for the measured four-query billing workload.

The Q01 and Q03 results are optimization findings. They should be retained and investigated rather than concealed. The results do not support a claim that dimensional reporting is universally faster than querying the normalized source.

## 6. Evidence files

Corrected-scale report outputs and benchmark evidence are retained under `reporting/evidence/`.

| Evidence file | Contents |
|---|---|
| `scale_validation_reconciliation_20261204.txt` | Corrected source and reporting row counts |
| `scale_validation_relationship_checks_20261204.txt` | Generated-record relationship checks |
| `scale_validation_q01_report_20261204.txt` | Corrected Q01 report execution |
| `scale_validation_q02_report_20261204.txt` | Q02 report execution |
| `scale_validation_q03_report_20261204.txt` | Q03 report execution |
| `scale_validation_q04_report_20261204.txt` | Q04 report execution and dynamic reconciliation |
| `scale_validation_q1_benchmark_20261204.txt` | Corrected Q01 source/reporting benchmark |
| `scale_validation_q2_benchmark_20261204.txt` | Q02 source/reporting benchmark |
| `scale_validation_q3_benchmark_20261204.txt` | Q03 five-round source/reporting benchmark |
| `scale_validation_q4_benchmark_20261204.txt` | Q04 five-round source/reporting benchmark |

Earlier benchmark logs and the previous 416,064-encounter scale results are historical evidence only. They must not be substituted for the corrected results in this document.

## 7. Provider department history limitation

The source provides current provider department assignments but does not provide historical effective dates. The initial `provider_department_history` records therefore capture the department observed during the reporting load and explicitly state that the historical effective date is unknown.

This establishes a forward-looking snapshot mechanism. It does not reconstruct or prove historical department assignments before the observation date.

## 8. Backup and recovery

The scale clinical source and reporting databases were backed up. Both backups were restored successfully into temporary verification databases using PostgreSQL restore tooling. The restored source table counts were checked against the pre-generation source backup.

The backup files and restore verification should be retained as recovery evidence. A successful restore test demonstrates that the backups are usable; it does not replace a documented operational recovery procedure.

## 9. Limitations and follow-up considerations

1. The scale dataset is synthetic performance-test data produced by duplicating complete patient histories under new identifiers. It is not real clinical growth.
2. The scale workload contains 500,001 encounters, approximately 3.61 times the original 138,688 encounters.
3. The duplicated patient histories retain repeated demographic and clinical/financial patterns, limiting the realism of distributions and clinical interpretation.
4. Q01 and Q02 ran source before reporting on each pass. Fixed execution order may introduce cache and order effects.
5. Q01 and Q03 were slower on the reporting implementation and warrant targeted query-plan and workload investigation.
6. Q03 is a descriptive subsequent-inpatient-admission measure, not a risk-adjusted unplanned readmission measure.
7. Provider department history records observed assignments; historical effective dates cannot be recovered from the available source.
8. Benchmarks do not measure ETL refresh duration, concurrent users, production network latency, or all possible production workloads.
9. The one-CPU, 1-GiB test environment is a constrained evaluation environment, not a full production-capacity certification.

## 10. Overall conclusion

The corrected scale test reached 500,001 encounters in an isolated PostgreSQL 16.15 environment. The reporting layer was populated, its 11 principal tables were reconciled to the source, and the four required business-question reports executed successfully. Orphan billing records were preserved and dynamically reconciled.

Performance results were mixed: Q02 and Q04 were faster on the reporting implementation, while Q01 and Q03 were slower. This is useful engineering evidence of workload-specific trade-offs and areas for further optimization.

The results do not establish universal query acceleration, genuine clinical growth, complete historical provider-department recovery, or production performance under concurrent load. Those limitations are part of the assessment and should remain explicit in the final submission.

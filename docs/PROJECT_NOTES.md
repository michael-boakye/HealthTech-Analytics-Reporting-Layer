# DE04 — HealthTech Analytics Reporting Layer
## Project Notes and Technical Walkthrough

## 1. Project purpose

The project delivers a separate PostgreSQL reporting layer for clinical analytics. It transforms data from a normalized clinical source into a dimensional reporting model that supports four mandatory business questions:

1. Monthly specialty workload.
2. Diagnosis and procedure combinations.
3. Thirty-day inpatient readmissions.
4. Revenue by specialty and month.

The reporting layer supports analytical queries without using the clinical source as the reporting database.

## 2. Architecture and environment

The environment uses PostgreSQL 16.15 in Docker.

The principal databases are:

- `clinical_source`: normalized clinical source.
- `healthtech_reporting`: separate analytical reporting database.

The ETL uses two restricted accounts:

- `de04_source_reader`: reads clinical data.
- `de04_reporting_writer`: writes to the reporting database.

The source transaction uses read-only, repeatable-read isolation.

Scale validation was conducted in a separate container, `healthtech-de04-scale3-postgres`, with its own persistent data volume, one CPU and 1 GiB memory.

The original clinical source was not used as the scale-test expansion target.

## 3. Dimensional reporting model

The reporting schema contains 11 tables.

**Dimensions**
- `dim_date`
- `dim_department`
- `dim_patient`
- `dim_provider`
- `dim_specialty`
- `dim_visit_type`

**Facts**
- `fact_encounter`
- `fact_billing_line`

**Bridge tables**
- `bridge_encounter_diagnosis`
- `bridge_encounter_procedure`

**History**
- `provider_department_history`

The encounter fact supports encounter-level workload and clinical activity analysis. Billing is stored at billing-line grain. Diagnosis and procedure bridge tables preserve their many-to-many relationships with encounters.

Unknown dimension members provide controlled handling of unresolved dimension references.

## 4. Source-data quality

The source contains missing references and orphan billing records. These are preserved and reported rather than silently discarded.

The expanded scale-test source contained:

- 285 missing patient references.
- 720 missing provider references.
- 933 orphan billing records.
- 927 distinct missing billing encounter IDs.
- Zero diagnoses with missing encounter references.
- Zero procedures with missing encounter references.

All 409,836 billing records were retained in the reporting fact. The 933 orphan rows have an explicit orphan flag and no encounter key.

Independent reconciliation found zero orphan-classification mismatches.

## 5. ETL implementation

The original loader is:

`reporting/etl/load_reporting.py`

The separate scale-test loader is:

`reporting/etl/load_reporting_scale3.py`

The scale loader:

1. Connects to the isolated scale-test clinical source.
2. Uses the restricted read-only source account.
3. Connects to the separate reporting database.
4. Uses the restricted reporting-writer account.
5. Checks that reporting tables are empty before the initial load.
6. Loads dimensions, facts, bridges and provider history.
7. Derives expected row counts and orphan counts from the source.
8. Reconciles the load before committing.

The original loader was not modified to perform the scale test.

## 6. Provider department history

The source provides a current provider-department snapshot but does not provide enough effective-dated records to reconstruct every historical assignment confidently.

The reporting history table records the observed initial snapshot. Its evidence basis explicitly states that the historical effective date is unknown.

This must not be presented as proof of historical department membership.

Future department changes should be captured prospectively with effective dates and supporting evidence.

## 7. Scale-test dataset

The scale test expanded six operational tables to three times their supplied row counts. Static reference tables were retained once.

| Source table | Final rows |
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

This is three times the supplied operational-table data, not three times every row including static reference tables.

The resulting 416,064 encounters do not reach the approximate 500,000-encounter workload estimate in the engagement brief.

## 8. Verified reporting row counts

| Reporting table | Rows |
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

Dimension counts include applicable unknown members.

## 9. Business-question results

### Q01 — Monthly specialty workload

- 864 monthly specialty and visit-type groups.
- 416,064 encounters represented.
- All 416,064 reporting fact encounters are represented in the groups.

### Q02 — Diagnosis and procedure combinations

- Encounters with diagnoses: 407,646.
- Encounters with procedures: 253,608.
- Encounters with both: 253,608.
- Distinct encounter-diagnosis-procedure combinations: 705,378.
- Distinct diagnosis codes: 37.
- Distinct procedure codes: 15.

These are observed co-occurrences, not evidence of causation or clinical appropriateness.

### Q03 — Thirty-day inpatient readmissions

- Inpatient encounters: 88,410.
- Eligible index encounters: 86,937.
- Qualifying readmissions: 6,861.
- Overall readmission rate: 7.89%.
- Excluded inpatient encounters: 1,473.

### Q04 — Revenue by specialty and month

- Billing records: 409,836.
- Linked billing records: 408,903.
- Orphan billing records: 933.
- Total billed charges: 795,822,621.03.
- Total recorded paid amount: 550,838,797.95.

Q04.5 contains fixed baseline expectations for the original dataset. It was not executed unchanged against the expanded dataset. Dynamic source-derived reconciliation was used instead, and the original SQL file was preserved.

## 10. Scale performance benchmarks

Each benchmark used one warm-up and five measured runs. The reported figures are medians of the five measured runs.

| Question | Source median | Reporting median | Reporting comparison |
|---|---:|---:|---:|
| Q01 | 1,560.700 ms | 2,746.993 ms | 76.0% slower |
| Q02 | 1,546.737 ms | 1,365.218 ms | 11.7% faster |
| Q03 | 1,172.568 ms | 2,056.949 ms | 75.4% slower |
| Q04 combined | 4,925.900 ms | 1,753.041 ms | 64.4% faster |

Q01 and Q02 ran source before reporting on every pass. This fixed order may introduce cache and execution-order bias.

Q03 and Q04 alternated execution order.

The results are mixed. They do not demonstrate that every reporting query is faster.

Q01 and Q03 are optimization opportunities. Q02 and Q04 performed faster on the reporting implementation.

These are SQL workload timings, not end-to-end ETL refresh or application response times.

## 11. Evidence locations

The six raw scale benchmark logs are:

- `reporting/evidence/scale3_q1_benchmark.txt`
- `reporting/evidence/scale3_q2_benchmark.txt`
- `reporting/evidence/scale3_q3_source_benchmark.txt`
- `reporting/evidence/scale3_q3_reporting_benchmark.txt`
- `reporting/evidence/scale3_q4_source_benchmark.txt`
- `reporting/evidence/scale3_q4_reporting_benchmark.txt`

The consolidated scale report is:

`docs/scale3_validation_and_performance.md`

## 12. Important limitations

1. The scale test represents three times the supplied operational-table data, not three times the approximate brief estimate.
2. The test contains 416,064 encounters, below the approximate 500,000-encounter estimate.
3. Q01 and Q03 were slower on the reporting implementation.
4. Q01 and Q02 benchmark execution order may introduce cache bias.
5. Historical provider department assignments cannot be reconstructed where effective-dated evidence is unavailable.
6. Benchmark timings do not measure the complete ETL refresh pipeline or production application response times.
7. The isolated scale test does not prove performance under every possible production concurrency or availability scenario.

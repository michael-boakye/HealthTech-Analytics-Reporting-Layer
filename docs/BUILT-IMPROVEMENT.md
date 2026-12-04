# Built Improvement: Preservation and Classification of Orphan Billing Records

## 1. Problem

The clinical source contains billing records whose encounter identifiers do not resolve to an encounter. Dropping these records would understate billing activity; assigning them to unrelated encounters would create false clinical and financial relationships.

## 2. Implemented improvement

The reporting layer preserves each billing record in `reporting.fact_billing_line`, retaining its original `source_encounter_id`.

The ETL resolves valid encounter references to `encounter_sk`. Where no encounter exists, it retains the billing row, leaves `encounter_sk` NULL, and sets `is_orphan_encounter` to TRUE.

The schema constraint `ck_billing_orphan_link` enforces consistency between the orphan flag and the encounter key. This makes unresolved billing visible without inventing relationships.

## 3. Scale-test results

The isolated three-copy scale dataset produced these independently verified results:

| Measure | Result |
|---|---:|
| Source billing rows | 409,836 |
| Reporting billing rows | 409,836 |
| Linked billing rows | 408,903 |
| Preserved orphan billing rows | 933 |
| Distinct missing encounter identifiers | 927 |
| Orphan classification mismatches | 0 |
| Total billed charges | 795,822,621.03 |
| Recorded payments | 550,838,797.95 |
| Orphan billed charges | 1,908,532.68 |
| Orphan recorded payments | 0.00 |

All 933 orphan rows were retained and correctly flagged. Billing row counts and financial totals reconciled.

## 4. Operational value

- Prevents billing records from disappearing during reporting loads.
- Prevents false encounter relationships.
- Makes unresolved references measurable and auditable.
- Supports separate analysis of linked and orphan billing.
- Retains original identifiers for source-system investigation.

## 5. Limitations

This improvement preserves and classifies unresolved references; it does not repair the clinical source or establish why a reference is missing.

The initial baseline loader has a fixed 311-orphan reconciliation expectation. The separate scale-test loader uses source-derived reconciliation and was used for the 933-orphan scale validation. The scale result must not be attributed to the baseline loader.

The current process is an initial load, not an automated incremental refresh service.

## 6. Implementation and evidence

- `reporting/etl/load_reporting.py` — baseline ETL implementation.
- `reporting/etl/load_reporting_scale3.py` — scale-test ETL with source-derived reconciliation.
- `reporting/sql/01_create_reporting_schema.sql` — orphan relationship constraint.
- `reporting/sql/04_relationship_integrity.sql` — relationship validation.
- `reporting/evidence/04_relationship_integrity.txt` — baseline integrity evidence.
- `docs/scale3_validation_and_performance.md` — scale-test reconciliation and results.

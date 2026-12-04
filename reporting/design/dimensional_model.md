# HealthTech Reporting Layer — Dimensional Model Design

## 1. Purpose and architecture

The reporting layer is a separate database, `healthtech_reporting`, populated
from the read-only clinical source, `clinical_source`.

Reporting transformations must never modify the clinical source.

The model uses separate encounter and billing facts, separate diagnosis and
procedure bridges, conformed dimensions, and effective-dated provider department
history. This avoids fact-table fanout and preserves source-level traceability.

The supplied extract contains 138,688 encounters, below the approximately
500,000 encounters described in the brief. Performance conclusions must state
the actual tested volume.

## 2. Tables and grain

| Table | Grain | Purpose |
|---|---|---|
| fact_encounter | One row per source encounter_id | Encounter workload and encounter-level reporting |
| fact_billing_line | One row per source billing_id | Billing charges and recorded payments |
| bridge_encounter_diagnosis | One row per source diagnosis_id | Encounter diagnosis records |
| bridge_encounter_procedure | One row per source procedure_id | Encounter procedure records |
| dim_patient | One row per source patient_id | Patient descriptive attributes |
| dim_provider | One row per source provider_id | Provider descriptive attributes |
| dim_specialty | One row per source specialty_id | Specialty descriptions |
| dim_department | One row per source department_id | Department and hospital descriptions |
| dim_visit_type | One row per normalized visit type | Outpatient, inpatient and emergency classification |
| dim_date | One row per calendar date | Shared role-playing date dimension |
| provider_department_history | One row per provider-department effective period | Prospective department history |

Use reporting surrogate keys for dimensions. Retain source identifiers in facts
and bridges for lineage, reconciliation and investigation.

## 3. Encounter fact

`fact_encounter` has exactly one row per source encounter.

It includes:
- Source encounter identifier.
- Patient, provider, specialty, department and visit-type dimension keys.
- Admission-date and discharge-date keys.
- Admission source and discharge disposition where supplied.
- Source identifiers and data-quality indicators.

Use `encounters.specialty_id` for encounter-level specialty attribution.
Retain provider specialty separately in `dim_provider`. Do not overwrite one
with the other: diagnosis found 1,397 provider-versus-encounter specialty
conflicts among valid provider links.

Use `encounters.department_id` for encounter department attribution when
present. Do not substitute the provider's current department as historical
evidence. There are 57,434 encounters without a department reference and
3,649 observed department conflicts from July 2025 to August 2026.

## 4. Billing fact

`fact_billing_line` has exactly one row per source billing record.

It includes:
- Source billing identifier and source encounter identifier.
- Linked encounter key when the encounter exists.
- Billed-date key.
- Specialty key inherited from the linked encounter when available.
- Charge amount, recorded paid amount, payer type and source payment status.

Retain all 136,612 source billing records, including the 311 records whose
encounter references are orphaned. Map unresolved encounter and specialty
references to explicit unknown members where required, while retaining the
original source identifiers.

Use `billing.billed_at` for billing month. Report `charge_amount` as billed
charges and `paid_amount` as recorded paid amount. Do not assume recorded paid
amount means cash collected. The source does not specify a currency.

Never aggregate billing by joining it directly to both diagnosis and procedure
bridges: multiple child records can multiply billing amounts.

## 5. Diagnosis and procedure bridges

`bridge_encounter_diagnosis` has one row per source `diagnosis_id`.
Preserve encounter identifier, ICD-10 code and description, primary indicator,
diagnosed date and source diagnosis identifier.

Retain primary and non-primary diagnoses. Q2 should support both all-diagnosis
and primary-diagnosis-only comparisons.

`bridge_encounter_procedure` has one row per source `procedure_id`.
Preserve encounter identifier, CPT code and description, performed date,
procedure provider identifier and source procedure identifier.

Keep these bridges separate. For Q2, first derive distinct encounter-level
diagnosis-code and procedure-code sets, then derive distinct
encounter/diagnosis-code/procedure-code co-occurrences. Do not interpret
co-occurrence as causation or clinical appropriateness.

## 6. Dimensions and dates

- `dim_patient`: one row per source patient.
- `dim_provider`: one row per source provider, retaining source specialty
  and current department as descriptive attributes.
- `dim_specialty`: one row per source specialty.
- `dim_department`: one row per source department and hospital attributes.
- `dim_visit_type`: normalized visit-type classification, retaining the
  original source value for audit.
- `dim_date`: one row per calendar date, reused for admission, discharge,
  billing, diagnosis and procedure dates.

Use explicit unknown dimension members for missing or invalid references.
Retain original source identifiers and quality flags so unknown mappings can
be counted and investigated. Unknown members must not represent real entities.

## 7. Provider department history

The source provides a provider's current department but no reliable
effective-dated department history. Encounter department references are absent
from September 2024 through June 2025. Current provider department therefore
cannot prove where a provider worked during that earlier period.

Create `provider_department_history` in the reporting layer. Record provider,
department, effective start, effective end, observation timestamp and evidence
basis.

At the first reporting snapshot, record the observed assignment from the
observation date forward. Do not backdate it to an invented transfer date.
On later refreshes, compare the source department with the latest recorded
assignment. When it changes, close the previous observed period and open a
new one. The actual change date between snapshots may be unknown; preserve
the observation date and disclose that limitation.

Do not create triggers or write operations in the clinical source.

## 8. Data quality and integrity

The reporting pipeline must:
1. Preserve source row counts and identifiers.
2. Map missing or orphan references to explicit unknown members.
3. Retain exceptional records for investigation rather than silently dropping them.
4. Reconcile source and reporting row counts and financial totals.
5. Distinguish missing references from non-null orphan references.
6. Never fabricate missing dates, currency, specialty, department history or
   accounting definitions.

Referential constraints may be applied within the reporting database. They
must not require modifications to the clinical source.

## 9. Business-question acceptance mapping

### Q1 — Monthly specialty workload

Use `fact_encounter`, grouped by admission month, encounter specialty and
visit type. Report encounter count and distinct patient count. Use encounter
specialty, not provider specialty, for attribution. Preserve unknown specialties
and disclose source specialty conflicts.

### Q2 — Common diagnosis/procedure combinations

Use the separate diagnosis and procedure bridges. Derive distinct
encounter-level code sets before calculating co-occurrence pairs. Report
encounter counts for each pair and provide all-diagnosis and primary-diagnosis
variants. Describe results as co-occurrence, not causation or appropriateness.

### Q3 — Thirty-day readmissions by specialty

Use inpatient encounters as index candidates. A provisional eligible index
requires a patient, admission date and valid discharge date. A subsequent
inpatient admission for the same patient must occur strictly after discharge
and within 30 days. Use an existence test so each index encounter is counted
at most once.

Source analysis found 29,470 inpatient encounters. Of these, 28,979 were
eligible; 491 were excluded (450 missing discharge dates and 41 reversed
date ranges). There were 2,287 eligible index encounters with a subsequent
inpatient admission within 30 days, a provisional rate of 7.89%.

This is a provisional subsequent-inpatient-encounter rate, not a definitive
unplanned readmission quality measure. Planned admissions and transfers are
not reliably identified. Overlapping index windows can qualify the same
subsequent admission against multiple index encounters. Disclose these limits.

### Q4 — Billing by specialty and month

Use `fact_billing_line`, grouped by billed month and the linked encounter's
encounter specialty. Report billed charges and recorded paid amount separately.
Reconcile linked and orphan billing records to source totals. Keep payment
status descriptive until its accounting meaning is confirmed. Do not describe
recorded paid amount as cash collected or billed charges as realized revenue.

## 10. Performance and scalability

Keep facts at their natural source grains. Avoid unnecessary wide joins and
fanout. Add indexes based on measured query plans and workload requirements.

Benchmark using the constrained environment: PostgreSQL 16, one CPU, 1 GiB
RAM, shared_buffers=128MB, work_mem=4MB and max_connections=100.

Report warm-run medians and a cold run where feasible. State actual row counts
and scale factor. A separate database on the same server does not provide
separate CPU or memory resources.

## 11. Implementation validation gates

Before approving the model:
- Reconcile every source encounter to one encounter fact row.
- Reconcile every source billing record to one billing fact row.
- Reconcile diagnosis and procedure bridge rows to source records.
- Verify unknown-member and orphan handling.
- Reconcile Q1-Q4 reporting outputs to source analysis.
- Validate indexes using query plans and measured timings.
- Test provider department history across consecutive reporting snapshots.

# HealthTech Reporting Layer - Entity Relationship Diagram

## Purpose

This diagram represents the implemented PostgreSQL reporting schema. Relationships shown are based on declared foreign-key constraints.

## Entity Relationship Diagram

```mermaid
erDiagram
    DIM_PATIENT ||--o{ FACT_ENCOUNTER : patient
    DIM_PROVIDER ||--o{ FACT_ENCOUNTER : provider
    DIM_SPECIALTY ||--o{ FACT_ENCOUNTER : encounter_specialty
    DIM_DEPARTMENT ||--o{ FACT_ENCOUNTER : encounter_department
    DIM_VISIT_TYPE ||--o{ FACT_ENCOUNTER : visit_type
    DIM_DATE ||--o{ FACT_ENCOUNTER : admission_date
    DIM_DATE ||--o{ FACT_ENCOUNTER : discharge_date
    FACT_ENCOUNTER ||--o{ BRIDGE_ENCOUNTER_DIAGNOSIS : diagnoses
    FACT_ENCOUNTER ||--o{ BRIDGE_ENCOUNTER_PROCEDURE : procedures
    DIM_DATE ||--o{ BRIDGE_ENCOUNTER_DIAGNOSIS : diagnosed_date
    DIM_DATE ||--o{ BRIDGE_ENCOUNTER_PROCEDURE : performed_date
    FACT_ENCOUNTER o|--o{ FACT_BILLING_LINE : billing
    DIM_SPECIALTY ||--o{ FACT_BILLING_LINE : encounter_specialty
    DIM_DATE ||--o{ FACT_BILLING_LINE : billed_date
    DIM_PROVIDER ||--o{ PROVIDER_DEPARTMENT_HISTORY : assignments
    DIM_DEPARTMENT ||--o{ PROVIDER_DEPARTMENT_HISTORY : department
```

## Table grains

| Table | Grain |
|---|---|
| FACT_ENCOUNTER | One row per source encounter |
| FACT_BILLING_LINE | One row per source billing record |
| BRIDGE_ENCOUNTER_DIAGNOSIS | One row per source diagnosis record |
| BRIDGE_ENCOUNTER_PROCEDURE | One row per source procedure record |
| DIM_PATIENT | One row per source patient |
| DIM_PROVIDER | One row per source provider |
| DIM_SPECIALTY | Source specialties plus an unknown member |
| DIM_DEPARTMENT | Source departments plus an unknown member |
| DIM_VISIT_TYPE | One row per normalized visit type |
| DIM_DATE | One row per calendar date plus an unknown member |
| PROVIDER_DEPARTMENT_HISTORY | One row per observed provider-department assignment |

## Implementation notes

- FACT_ENCOUNTER contains exactly one row per source encounter.
- FACT_BILLING_LINE preserves every source billing record, including orphan records.
- Orphan billing records retain their original source encounter identifier, have a NULL linked encounter key, and use the unknown specialty member.
- Encounter specialty comes from encounters.specialty_id. Provider specialty remains separate.
- Encounter department comes from encounters.department_id when available. Provider current department is not substituted as historical evidence.
- Diagnosis and procedure bridges remain separate to prevent join fanout.
- Billing charges and recorded paid amounts are reported separately.
- Charge amounts must not be described as realized revenue or paid amounts as cash collected without accounting definitions.

## Provider department history

The history table references provider and department dimensions.

Its effective_from and effective_to columns are date attributes, not foreign keys to DIM_DATE.

The initial source snapshot records the department observed during the reporting-layer load. Its actual historical effective date is unknown.

The source does not provide sufficient historical assignment evidence to reconstruct past department changes. Subsequent changes must be captured prospectively, without inventing earlier effective dates.

## Reporting safeguards

1. Reconcile encounter fact rows to source encounters.
2. Reconcile billing fact rows to all source billing records, including orphans.
3. Reconcile diagnosis and procedure bridges independently.
4. Preserve missing and orphan references for investigation.
5. Prevent billing, diagnosis and procedure fanout.
6. Treat diagnosis/procedure combinations as co-occurrence, not causation.
7. Report billed charges separately from recorded paid amounts.
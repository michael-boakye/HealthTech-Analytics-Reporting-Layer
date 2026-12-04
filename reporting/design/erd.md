# HealthTech Reporting Layer — Entity Relationship Diagram

The diagram below represents the implemented PostgreSQL reporting schema.
It is derived from `reporting/sql/01_create_reporting_schema.sql`.

## Mermaid ERD

```mermaid
erDiagram
    DIM_SPECIALTY ||--o{ DIM_PROVIDER : "classifies"
    DIM_DEPARTMENT ||--o{ DIM_PROVIDER : "current department"

    DIM_PATIENT ||--o{ FACT_ENCOUNTER : "patient"
    DIM_PROVIDER ||--o{ FACT_ENCOUNTER : "attending provider"
    DIM_DEPARTMENT ||--o{ FACT_ENCOUNTER : "encounter department"
    DIM_SPECIALTY ||--o{ FACT_ENCOUNTER : "encounter specialty"
    DIM_VISIT_TYPE ||--o{ FACT_ENCOUNTER : "visit classification"

    DIM_DATE ||--o{ FACT_ENCOUNTER : "admission date"
    DIM_DATE ||--o{ FACT_ENCOUNTER : "discharge date"

    FACT_ENCOUNTER ||--o{ BRIDGE_ENCOUNTER_DIAGNOSIS : "has diagnoses"
    FACT_ENCOUNTER ||--o{ BRIDGE_ENCOUNTER_PROCEDURE : "has procedures"
    DIM_PROVIDER ||--o{ BRIDGE_ENCOUNTER_PROCEDURE : "performed by"
    DIM_DATE ||--o{ BRIDGE_ENCOUNTER_DIAGNOSIS : "diagnosed date"
    DIM_DATE ||--o{ BRIDGE_ENCOUNTER_PROCEDURE : "performed date"

    FACT_ENCOUNTER o|--o{ FACT_BILLING_LINE : "linked billing lines"
    DIM_SPECIALTY ||--o{ FACT_BILLING_LINE : "billing specialty"
    DIM_DATE ||--o{ FACT_BILLING_LINE : "billed date"

    DIM_PROVIDER ||--o{ PROVIDER_DEPARTMENT_HISTORY : "observed assignments"
    DIM_DEPARTMENT ||--o{ PROVIDER_DEPARTMENT_HISTORY : "department assignments"

    DIM_PATIENT {
        BIGINT patient_sk PK
        INTEGER source_patient_id UK
        BOOLEAN is_unknown
    }

    DIM_SPECIALTY {
        BIGINT specialty_sk PK
        INTEGER source_specialty_id UK
        TEXT specialty_name
        BOOLEAN is_unknown
    }

    DIM_DEPARTMENT {
        BIGINT department_sk PK
        INTEGER source_department_id UK
        TEXT department_name
        INTEGER hospital_id
        TEXT hospital_name
        BOOLEAN is_unknown
    }

    DIM_PROVIDER {
        BIGINT provider_sk PK
        INTEGER source_provider_id UK
        BIGINT specialty_sk FK
        BIGINT current_department_sk FK
        TEXT full_name
        TEXT npi
        BOOLEAN active
        BOOLEAN is_unknown
    }

    DIM_VISIT_TYPE {
        BIGINT visit_type_sk PK
        TEXT normalized_visit_type UK
        TEXT source_visit_type
        BOOLEAN is_unknown
    }

    DIM_DATE {
        INTEGER date_sk PK
        DATE date_value UK
        SMALLINT calendar_year
        SMALLINT calendar_quarter
        SMALLINT calendar_month
        DATE month_start
        BOOLEAN is_unknown
    }

    FACT_ENCOUNTER {
        BIGINT encounter_sk PK
        INTEGER source_encounter_id UK
        BIGINT patient_sk FK
        BIGINT provider_sk FK
        BIGINT department_sk FK
        BIGINT specialty_sk FK
        BIGINT visit_type_sk FK
        INTEGER admission_date_sk FK
        INTEGER discharge_date_sk FK
        DATE admission_date
        DATE discharge_date
        BOOLEAN has_missing_discharge_date
        BOOLEAN has_reversed_dates
    }

    FACT_BILLING_LINE {
        BIGINT billing_line_sk PK
        INTEGER source_billing_id UK
        BIGINT encounter_sk FK
        BIGINT specialty_sk FK
        INTEGER billed_date_sk FK
        NUMERIC charge_amount
        NUMERIC paid_amount
        TEXT payer_type
        TEXT payment_status
        BOOLEAN is_orphan_encounter
    }

    BRIDGE_ENCOUNTER_DIAGNOSIS {
        BIGINT diagnosis_bridge_sk PK
        INTEGER source_diagnosis_id UK
        BIGINT encounter_sk FK
        INTEGER diagnosed_date_sk FK
        TEXT diagnosis_code
        TEXT diagnosis_description
        BOOLEAN is_primary
    }

    BRIDGE_ENCOUNTER_PROCEDURE {
        BIGINT procedure_bridge_sk PK
        INTEGER source_procedure_id UK
        BIGINT encounter_sk FK
        BIGINT provider_sk FK
        INTEGER performed_date_sk FK
        TEXT procedure_code
        TEXT procedure_description
    }

    PROVIDER_DEPARTMENT_HISTORY {
        BIGINT provider_department_history_sk PK
        BIGINT provider_sk FK
        BIGINT department_sk FK
        DATE effective_from
        DATE effective_to
        TIMESTAMPTZ observed_at
        TEXT evidence_basis
    }
```

## Relationship and modelling notes

- `fact_encounter` is the central encounter-grain fact table.
- `fact_billing_line` retains every source billing record. Its nullable `encounter_sk` allows orphan billing records to remain available for reconciliation.
- Diagnosis and procedure bridges preserve their independent source-record grains. They must be aggregated independently when reporting to avoid fanout.
- `dim_date` is a role-playing dimension used for admission, discharge, billing, diagnosis and procedure dates.
- `dim_provider.current_department_sk` represents the current department assignment in the provider dimension.
- `provider_department_history` records observed department assignments, with evidence and observation timestamps. It does not invent historical transfer dates.
- Unknown dimension members support unresolved source references. Date key `0` represents an unknown or missing date.
- Source identifiers retained as descriptive columns are not necessarily foreign keys. The enforced relationships are those declared in the physical schema.

## Reporting safeguards

1. Reconcile encounter fact rows to source encounters.
2. Reconcile billing fact rows to all source billing records, including orphans.
3. Reconcile diagnosis and procedure bridges independently.
4. Preserve missing and orphan references for investigation.
5. Prevent billing, diagnosis and procedure fanout.
6. Treat diagnosis/procedure combinations as co-occurrence, not causation.
7. Report billed charges separately from recorded paid amounts.
8. Keep payment status descriptive until its accounting meaning is confirmed.
9. Do not describe recorded paid amounts as cash collected or billed charges as realized revenue.

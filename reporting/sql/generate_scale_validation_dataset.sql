
\set ON_ERROR_STOP on
\timing on

-- DE04: Controlled scale-data generation
-- Duplicates complete histories for a deterministic patient cohort.
-- Synthetic records are for performance testing, not real clinical events.
--
-- Expected starting encounters: 416,064
-- Expected added patients:       24,391
-- Expected added encounters:     83,937
-- Expected final encounters:    500,001

BEGIN;

SET LOCAL lock_timeout = '30s';
SET LOCAL statement_timeout = '0';

SELECT pg_advisory_xact_lock(74004, 500);

-- Create a persistent record of this one-time generation.
CREATE TABLE IF NOT EXISTS public.de04_scale_generation_manifest (
    generation_id       bigserial PRIMARY KEY,
    generated_at        timestamptz NOT NULL DEFAULT clock_timestamp(),
    method              text NOT NULL,
    original_encounters bigint NOT NULL,
    added_patients      bigint NOT NULL,
    added_encounters    bigint NOT NULL,
    added_diagnoses     bigint NOT NULL,
    added_procedures    bigint NOT NULL,
    added_billing       bigint NOT NULL,
    final_encounters    bigint NOT NULL
);

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM clinical.encounters) <> 416064 THEN
        RAISE EXCEPTION
            'Unexpected starting encounter count. Expected 416064.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.de04_scale_generation_manifest
    ) THEN
        RAISE EXCEPTION
            'Scale generation has already been recorded. Refusing to run again.';
    END IF;
END;
$$;

-- Select complete patient histories using a deterministic hash ordering.
CREATE TEMP TABLE selected_patients ON COMMIT DROP AS
WITH patient_counts AS (
    SELECT e.patient_id, COUNT(*) AS encounter_count
    FROM clinical.encounters e
    WHERE e.patient_id IS NOT NULL
      AND EXISTS (
          SELECT 1
          FROM clinical.patients p
          WHERE p.patient_id = e.patient_id
      )
    GROUP BY e.patient_id
),
ranked AS (
    SELECT
        patient_id,
        encounter_count,
        SUM(encounter_count) OVER (
            ORDER BY md5(patient_id::text), patient_id
            ROWS UNBOUNDED PRECEDING
        ) AS cumulative_encounters
    FROM patient_counts
)
SELECT patient_id
FROM ranked
WHERE cumulative_encounters - encounter_count < 83936;

-- Assign new patient IDs above the existing maximum.
CREATE TEMP TABLE patient_map ON COMMIT DROP AS
SELECT
    p.patient_id AS old_id,
    (
        (SELECT MAX(patient_id) FROM clinical.patients)
        + ROW_NUMBER() OVER (ORDER BY p.patient_id)
    )::integer AS new_id
FROM selected_patients p;

-- Assign new encounter IDs above the existing maximum.
CREATE TEMP TABLE encounter_map ON COMMIT DROP AS
SELECT
    e.encounter_id AS old_id,
    (
        (SELECT MAX(encounter_id) FROM clinical.encounters)
        + ROW_NUMBER() OVER (ORDER BY e.encounter_id)
    )::integer AS new_id
FROM clinical.encounters e
JOIN selected_patients p USING (patient_id);

-- Assign new diagnosis IDs.
CREATE TEMP TABLE diagnosis_map ON COMMIT DROP AS
SELECT
    d.diagnosis_id AS old_id,
    (
        (SELECT MAX(diagnosis_id) FROM clinical.diagnoses)
        + ROW_NUMBER() OVER (ORDER BY d.diagnosis_id)
    )::integer AS new_id
FROM clinical.diagnoses d
JOIN encounter_map e ON e.old_id = d.encounter_id;

-- Assign new procedure IDs.
CREATE TEMP TABLE procedure_map ON COMMIT DROP AS
SELECT
    p.procedure_id AS old_id,
    (
        (SELECT MAX(procedure_id) FROM clinical.procedures)
        + ROW_NUMBER() OVER (ORDER BY p.procedure_id)
    )::integer AS new_id
FROM clinical.procedures p
JOIN encounter_map e ON e.old_id = p.encounter_id;

-- Assign new billing IDs.
CREATE TEMP TABLE billing_map ON COMMIT DROP AS
SELECT
    b.billing_id AS old_id,
    (
        (SELECT MAX(billing_id) FROM clinical.billing)
        + ROW_NUMBER() OVER (ORDER BY b.billing_id)
    )::integer AS new_id
FROM clinical.billing b
JOIN encounter_map e ON e.old_id = b.encounter_id;

-- Check the cohort before inserting anything.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM patient_map) <> 24391 THEN
        RAISE EXCEPTION 'Unexpected patient cohort size.';
    END IF;

    IF (SELECT COUNT(*) FROM encounter_map) <> 83937 THEN
        RAISE EXCEPTION 'Unexpected encounter cohort size.';
    END IF;

    IF (SELECT COUNT(*) FROM diagnosis_map) <> 155163 THEN
        RAISE EXCEPTION 'Unexpected diagnosis cohort size.';
    END IF;

    IF (SELECT COUNT(*) FROM procedure_map) <> 76462 THEN
        RAISE EXCEPTION 'Unexpected procedure cohort size.';
    END IF;

    IF (SELECT COUNT(*) FROM billing_map) <> 82533 THEN
        RAISE EXCEPTION 'Unexpected billing cohort size.';
    END IF;
END;
$$;

-- Copy patients with new patient IDs.
INSERT INTO clinical.patients (
    patient_id,
    first_name,
    last_name,
    date_of_birth,
    sex,
    city,
    region,
    registered_at
)
SELECT
    m.new_id,
    p.first_name,
    p.last_name,
    p.date_of_birth,
    p.sex,
    p.city,
    p.region,
    p.registered_at
FROM clinical.patients p
JOIN patient_map m ON m.old_id = p.patient_id;

-- Copy encounters with new encounter IDs and patient references.
-- Provider, department and specialty references remain unchanged.
INSERT INTO clinical.encounters (
    encounter_id,
    patient_id,
    provider_id,
    department_id,
    visit_type,
    admission_date,
    discharge_date,
    admission_source,
    discharge_disposition,
    specialty_id
)
SELECT
    em.new_id,
    pm.new_id,
    e.provider_id,
    e.department_id,
    e.visit_type,
    e.admission_date,
    e.discharge_date,
    e.admission_source,
    e.discharge_disposition,
    e.specialty_id
FROM clinical.encounters e
JOIN encounter_map em ON em.old_id = e.encounter_id
JOIN patient_map pm ON pm.old_id = e.patient_id;

-- Copy diagnoses with remapped diagnosis and encounter IDs.
INSERT INTO clinical.diagnoses (
    diagnosis_id,
    encounter_id,
    icd10_code,
    icd10_description,
    is_primary,
    diagnosed_at
)
SELECT
    dm.new_id,
    em.new_id,
    d.icd10_code,
    d.icd10_description,
    d.is_primary,
    d.diagnosed_at
FROM clinical.diagnoses d
JOIN diagnosis_map dm ON dm.old_id = d.diagnosis_id
JOIN encounter_map em ON em.old_id = d.encounter_id;

-- Copy procedures with remapped procedure and encounter IDs.
INSERT INTO clinical.procedures (
    procedure_id,
    encounter_id,
    cpt_code,
    cpt_description,
    performed_at,
    provider_id
)
SELECT
    pm.new_id,
    em.new_id,
    p.cpt_code,
    p.cpt_description,
    p.performed_at,
    p.provider_id
FROM clinical.procedures p
JOIN procedure_map pm ON pm.old_id = p.procedure_id
JOIN encounter_map em ON em.old_id = p.encounter_id;

-- Copy billing with remapped billing and encounter IDs.
INSERT INTO clinical.billing (
    billing_id,
    encounter_id,
    charge_amount,
    payer_type,
    billed_at,
    paid_amount,
    payment_status
)
SELECT
    bm.new_id,
    em.new_id,
    b.charge_amount,
    b.payer_type,
    b.billed_at,
    b.paid_amount,
    b.payment_status
FROM clinical.billing b
JOIN billing_map bm ON bm.old_id = b.billing_id
JOIN encounter_map em ON em.old_id = b.encounter_id;

-- Verify the complete result before committing.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM clinical.patients) <> 145951 THEN
        RAISE EXCEPTION 'Patient total validation failed.';
    END IF;

    IF (SELECT COUNT(*) FROM clinical.encounters) <> 500001 THEN
        RAISE EXCEPTION 'Encounter total validation failed.';
    END IF;

    IF (SELECT COUNT(*) FROM clinical.diagnoses) <> 921999 THEN
        RAISE EXCEPTION 'Diagnosis total validation failed.';
    END IF;

    IF (SELECT COUNT(*) FROM clinical.procedures) <> 455593 THEN
        RAISE EXCEPTION 'Procedure total validation failed.';
    END IF;

    IF (SELECT COUNT(*) FROM clinical.billing) <> 492369 THEN
        RAISE EXCEPTION 'Billing total validation failed.';
    END IF;
END;
$$;

-- Record the generation and its exact row counts.
INSERT INTO public.de04_scale_generation_manifest (
    method,
    original_encounters,
    added_patients,
    added_encounters,
    added_diagnoses,
    added_procedures,
    added_billing,
    final_encounters
)
SELECT
    'Deterministic complete-patient-history duplication for controlled scale testing',
    416064,
    (SELECT COUNT(*) FROM patient_map),
    (SELECT COUNT(*) FROM encounter_map),
    (SELECT COUNT(*) FROM diagnosis_map),
    (SELECT COUNT(*) FROM procedure_map),
    (SELECT COUNT(*) FROM billing_map),
    (SELECT COUNT(*) FROM clinical.encounters);

ANALYZE clinical.patients;
ANALYZE clinical.encounters;
ANALYZE clinical.diagnoses;
ANALYZE clinical.procedures;
ANALYZE clinical.billing;

COMMIT;

\echo 'Scale generation committed successfully.'

SELECT *
FROM public.de04_scale_generation_manifest;

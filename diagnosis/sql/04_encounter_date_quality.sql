-- DE04: Encounter date-quality diagnosis.
-- Purpose: assess whether encounter dates support reliable reporting.
-- Database: clinical_source. Read-only investigation.

\timing on

-- Part 1: Overall date-quality summary.
SELECT
    COUNT(*) AS total_encounters,
    COUNT(*) FILTER (
        WHERE admission_date IS NULL
    ) AS missing_admission_dates,
    COUNT(*) FILTER (
        WHERE discharge_date IS NULL
    ) AS missing_discharge_dates,
    COUNT(*) FILTER (
        WHERE admission_date IS NOT NULL
          AND discharge_date IS NOT NULL
          AND discharge_date < admission_date
    ) AS discharge_before_admission,
    COUNT(*) FILTER (
        WHERE admission_date IS NOT NULL
          AND discharge_date = admission_date
    ) AS same_day_encounters,
    MIN(admission_date) AS earliest_admission,
    MAX(admission_date) AS latest_admission,
    MIN(discharge_date) AS earliest_discharge,
    MAX(discharge_date) AS latest_discharge
FROM clinical.encounters;

-- Part 2: Same-day and invalid date patterns by visit type.
SELECT
    visit_type,
    COUNT(*) AS total_encounters,
    COUNT(*) FILTER (
        WHERE discharge_date = admission_date
    ) AS same_day_encounters,
    COUNT(*) FILTER (
        WHERE discharge_date IS NULL
    ) AS missing_discharge_dates,
    COUNT(*) FILTER (
        WHERE admission_date IS NOT NULL
          AND discharge_date IS NOT NULL
          AND discharge_date < admission_date
    ) AS discharge_before_admission
FROM clinical.encounters
GROUP BY visit_type
ORDER BY visit_type NULLS LAST;

-- Part 3: Display examples of encounters with invalid date sequences.
SELECT
    encounter_id,
    patient_id,
    visit_type,
    admission_date,
    discharge_date,
    specialty_id
FROM clinical.encounters
WHERE admission_date IS NOT NULL
  AND discharge_date IS NOT NULL
  AND discharge_date < admission_date
ORDER BY admission_date, encounter_id
LIMIT 20;
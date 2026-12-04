-- DE04: Specialty consistency and department coverage.
-- Purpose: assess specialty agreement and historical department availability.
-- Database: clinical_source. Read-only investigation.

\timing on

-- Part 1: Compare encounter specialty with the linked provider specialty.
SELECT
    COUNT(*) AS valid_provider_links,
    COUNT(*) FILTER (
        WHERE e.specialty_id = p.specialty_id
    ) AS matching_specialties,
    COUNT(*) FILTER (
        WHERE e.specialty_id <> p.specialty_id
    ) AS conflicting_specialties,
    COUNT(*) FILTER (
        WHERE e.specialty_id IS NULL
    ) AS missing_encounter_specialty,
    COUNT(*) FILTER (
        WHERE p.specialty_id IS NULL
    ) AS missing_provider_specialty
FROM clinical.encounters e
JOIN clinical.providers p
    ON p.provider_id = e.provider_id;

-- Part 2: Identify the most common specialty disagreements.
SELECT
    es.specialty_name AS encounter_specialty,
    ps.specialty_name AS provider_specialty,
    COUNT(*) AS conflicting_encounters
FROM clinical.encounters e
JOIN clinical.providers p
    ON p.provider_id = e.provider_id
LEFT JOIN clinical.specialties es
    ON es.specialty_id = e.specialty_id
LEFT JOIN clinical.specialties ps
    ON ps.specialty_id = p.specialty_id
WHERE e.specialty_id <> p.specialty_id
GROUP BY es.specialty_name, ps.specialty_name
ORDER BY conflicting_encounters DESC
LIMIT 15;

-- Part 3: Measure department coverage by admission month.
SELECT
    DATE_TRUNC('month', admission_date)::date AS reporting_month,
    COUNT(*) AS total_encounters,
    COUNT(*) FILTER (
        WHERE department_id IS NOT NULL
    ) AS encounters_with_department,
    COUNT(*) FILTER (
        WHERE department_id IS NULL
    ) AS encounters_without_department,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE department_id IS NOT NULL
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS department_coverage_percent
FROM clinical.encounters
WHERE admission_date IS NOT NULL
GROUP BY DATE_TRUNC('month', admission_date)
ORDER BY reporting_month;
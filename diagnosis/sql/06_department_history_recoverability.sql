-- DE04: Department-history recoverability.
-- Purpose: compare encounter department evidence with the provider's
-- currently recorded department, where both are available.
-- Database: clinical_source. Read-only investigation.

\timing on

-- Part 1: Inspect the department information currently held for providers.
SELECT
    COUNT(*) AS total_providers,
    COUNT(*) FILTER (
        WHERE department_id IS NOT NULL
    ) AS providers_with_current_department,
    COUNT(*) FILTER (
        WHERE department_id IS NULL
    ) AS providers_without_current_department
FROM clinical.providers;

-- Part 2: Compare encounter department with provider current department
-- from July 2025, when encounter department coverage begins.
SELECT
    COUNT(*) AS total_encounters,
    COUNT(*) FILTER (
        WHERE p.provider_id IS NOT NULL
    ) AS encounters_with_valid_provider,
    COUNT(*) FILTER (
        WHERE p.provider_id IS NULL
    ) AS encounters_without_valid_provider,
    COUNT(*) FILTER (
        WHERE e.department_id IS NOT NULL
          AND p.department_id IS NOT NULL
          AND e.department_id = p.department_id
    ) AS department_matches,
    COUNT(*) FILTER (
        WHERE e.department_id IS NOT NULL
          AND p.department_id IS NOT NULL
          AND e.department_id <> p.department_id
    ) AS department_conflicts
FROM clinical.encounters e
LEFT JOIN clinical.providers p
    ON p.provider_id = e.provider_id
WHERE e.admission_date >= DATE '2025-07-01';

-- Part 3: Examine agreement by month.
SELECT
    DATE_TRUNC('month', e.admission_date)::date AS reporting_month,
    COUNT(*) AS total_encounters,
    COUNT(*) FILTER (
        WHERE p.provider_id IS NOT NULL
    ) AS encounters_with_valid_provider,
    COUNT(*) FILTER (
        WHERE p.provider_id IS NULL
    ) AS encounters_without_valid_provider,
    COUNT(*) FILTER (
        WHERE e.department_id = p.department_id
    ) AS department_matches,
    COUNT(*) FILTER (
        WHERE e.department_id IS NOT NULL
          AND p.department_id IS NOT NULL
          AND e.department_id <> p.department_id
    ) AS department_conflicts
FROM clinical.encounters e
LEFT JOIN clinical.providers p
    ON p.provider_id = e.provider_id
WHERE e.admission_date >= DATE '2025-07-01'
GROUP BY DATE_TRUNC('month', e.admission_date)
ORDER BY reporting_month;
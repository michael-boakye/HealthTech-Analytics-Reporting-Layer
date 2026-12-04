-- DE04: Original source relationship integrity.
-- Purpose: identify missing and orphaned references.
-- A missing reference is NULL; an orphan is a non-NULL ID
-- that does not match a record in the referenced table.

\timing on

SELECT
    'billing.encounter_id -> encounters.encounter_id' AS relationship,
    COUNT(*) FILTER (WHERE b.encounter_id IS NULL) AS missing_references,
    COUNT(*) FILTER (
        WHERE b.encounter_id IS NOT NULL
          AND e.encounter_id IS NULL
    ) AS orphan_references
FROM clinical.billing b
LEFT JOIN clinical.encounters e
    ON e.encounter_id = b.encounter_id

UNION ALL

SELECT
    'diagnoses.encounter_id -> encounters.encounter_id',
    COUNT(*) FILTER (WHERE d.encounter_id IS NULL),
    COUNT(*) FILTER (
        WHERE d.encounter_id IS NOT NULL
          AND e.encounter_id IS NULL
    )
FROM clinical.diagnoses d
LEFT JOIN clinical.encounters e
    ON e.encounter_id = d.encounter_id

UNION ALL

SELECT
    'encounters.department_id -> departments.department_id',
    COUNT(*) FILTER (WHERE e.department_id IS NULL),
    COUNT(*) FILTER (
        WHERE e.department_id IS NOT NULL
          AND d.department_id IS NULL
    )
FROM clinical.encounters e
LEFT JOIN clinical.departments d
    ON d.department_id = e.department_id

UNION ALL

SELECT
    'encounters.patient_id -> patients.patient_id',
    COUNT(*) FILTER (WHERE e.patient_id IS NULL),
    COUNT(*) FILTER (
        WHERE e.patient_id IS NOT NULL
          AND p.patient_id IS NULL
    )
FROM clinical.encounters e
LEFT JOIN clinical.patients p
    ON p.patient_id = e.patient_id

UNION ALL

SELECT
    'encounters.provider_id -> providers.provider_id',
    COUNT(*) FILTER (WHERE e.provider_id IS NULL),
    COUNT(*) FILTER (
        WHERE e.provider_id IS NOT NULL
          AND p.provider_id IS NULL
    )
FROM clinical.encounters e
LEFT JOIN clinical.providers p
    ON p.provider_id = e.provider_id

UNION ALL

SELECT
    'encounters.specialty_id -> specialties.specialty_id',
    COUNT(*) FILTER (WHERE e.specialty_id IS NULL),
    COUNT(*) FILTER (
        WHERE e.specialty_id IS NOT NULL
          AND s.specialty_id IS NULL
    )
FROM clinical.encounters e
LEFT JOIN clinical.specialties s
    ON s.specialty_id = e.specialty_id

UNION ALL

SELECT
    'procedures.encounter_id -> encounters.encounter_id',
    COUNT(*) FILTER (WHERE pr.encounter_id IS NULL),
    COUNT(*) FILTER (
        WHERE pr.encounter_id IS NOT NULL
          AND e.encounter_id IS NULL
    )
FROM clinical.procedures pr
LEFT JOIN clinical.encounters e
    ON e.encounter_id = pr.encounter_id

UNION ALL

SELECT
    'procedures.provider_id -> providers.provider_id',
    COUNT(*) FILTER (WHERE pr.provider_id IS NULL),
    COUNT(*) FILTER (
        WHERE pr.provider_id IS NOT NULL
          AND p.provider_id IS NULL
    )
FROM clinical.procedures pr
LEFT JOIN clinical.providers p
    ON p.provider_id = pr.provider_id

UNION ALL

SELECT
    'providers.department_id -> departments.department_id',
    COUNT(*) FILTER (WHERE p.department_id IS NULL),
    COUNT(*) FILTER (
        WHERE p.department_id IS NOT NULL
          AND d.department_id IS NULL
    )
FROM clinical.providers p
LEFT JOIN clinical.departments d
    ON d.department_id = p.department_id

UNION ALL

SELECT
    'providers.specialty_id -> specialties.specialty_id',
    COUNT(*) FILTER (WHERE p.specialty_id IS NULL),
    COUNT(*) FILTER (
        WHERE p.specialty_id IS NOT NULL
          AND s.specialty_id IS NULL
    )
FROM clinical.providers p
LEFT JOIN clinical.specialties s
    ON s.specialty_id = p.specialty_id

ORDER BY relationship;
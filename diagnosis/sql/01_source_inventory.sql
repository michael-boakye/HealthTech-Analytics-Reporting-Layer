-- DE04: Original clinical source inventory.
-- Purpose: establish the source table volumes and available columns.
-- Database: clinical_source. This script is read-only.

\timing on

-- Part 1: Count records in every source table.
SELECT 'billing' AS table_name, COUNT(*) AS row_count FROM clinical.billing
UNION ALL
SELECT 'departments', COUNT(*) FROM clinical.departments
UNION ALL
SELECT 'diagnoses', COUNT(*) FROM clinical.diagnoses
UNION ALL
SELECT 'encounters', COUNT(*) FROM clinical.encounters
UNION ALL
SELECT 'patients', COUNT(*) FROM clinical.patients
UNION ALL
SELECT 'procedures', COUNT(*) FROM clinical.procedures
UNION ALL
SELECT 'providers', COUNT(*) FROM clinical.providers
UNION ALL
SELECT 'specialties', COUNT(*) FROM clinical.specialties
ORDER BY table_name;

-- Part 2: List the columns and data types in the source schema.
SELECT
    table_name,
    ordinal_position,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'clinical'
ORDER BY table_name, ordinal_position;
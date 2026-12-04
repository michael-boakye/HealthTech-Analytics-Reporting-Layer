-- DE04: Reporting relationship integrity validation
-- Expected: Zero violations across 15 checks.
SELECT 'Encounter: patient dimension' AS check_name, COUNT(*) AS violations FROM reporting.fact_encounter f LEFT JOIN reporting.dim_patient d ON d.patient_sk = f.patient_sk WHERE d.patient_sk IS NULL
UNION ALL SELECT 'Encounter: provider dimension', COUNT(*) FROM reporting.fact_encounter f LEFT JOIN reporting.dim_provider d ON d.provider_sk = f.provider_sk WHERE d.provider_sk IS NULL
UNION ALL SELECT 'Encounter: department dimension', COUNT(*) FROM reporting.fact_encounter f LEFT JOIN reporting.dim_department d ON d.department_sk = f.department_sk WHERE d.department_sk IS NULL
UNION ALL SELECT 'Encounter: specialty dimension', COUNT(*) FROM reporting.fact_encounter f LEFT JOIN reporting.dim_specialty d ON d.specialty_sk = f.specialty_sk WHERE d.specialty_sk IS NULL
UNION ALL SELECT 'Encounter: visit type dimension', COUNT(*) FROM reporting.fact_encounter f LEFT JOIN reporting.dim_visit_type d ON d.visit_type_sk = f.visit_type_sk WHERE d.visit_type_sk IS NULL
UNION ALL SELECT 'Encounter: admission date dimension', COUNT(*) FROM reporting.fact_encounter f LEFT JOIN reporting.dim_date d ON d.date_sk = f.admission_date_sk WHERE d.date_sk IS NULL
UNION ALL SELECT 'Encounter: discharge date dimension', COUNT(*) FROM reporting.fact_encounter f LEFT JOIN reporting.dim_date d ON d.date_sk = f.discharge_date_sk WHERE d.date_sk IS NULL
UNION ALL SELECT 'Billing: specialty dimension', COUNT(*) FROM reporting.fact_billing_line f LEFT JOIN reporting.dim_specialty d ON d.specialty_sk = f.specialty_sk WHERE d.specialty_sk IS NULL
UNION ALL SELECT 'Billing: billed date dimension', COUNT(*) FROM reporting.fact_billing_line f LEFT JOIN reporting.dim_date d ON d.date_sk = f.billed_date_sk WHERE d.date_sk IS NULL
UNION ALL SELECT 'Diagnosis bridge: encounter', COUNT(*) FROM reporting.bridge_encounter_diagnosis b LEFT JOIN reporting.fact_encounter f ON f.encounter_sk = b.encounter_sk WHERE f.encounter_sk IS NULL
UNION ALL SELECT 'Procedure bridge: encounter', COUNT(*) FROM reporting.bridge_encounter_procedure b LEFT JOIN reporting.fact_encounter f ON f.encounter_sk = b.encounter_sk WHERE f.encounter_sk IS NULL
UNION ALL SELECT 'Procedure bridge: provider', COUNT(*) FROM reporting.bridge_encounter_procedure b LEFT JOIN reporting.dim_provider d ON d.provider_sk = b.provider_sk WHERE d.provider_sk IS NULL
UNION ALL SELECT 'Provider history: provider', COUNT(*) FROM reporting.provider_department_history h LEFT JOIN reporting.dim_provider d ON d.provider_sk = h.provider_sk WHERE d.provider_sk IS NULL
UNION ALL SELECT 'Provider history: department', COUNT(*) FROM reporting.provider_department_history h LEFT JOIN reporting.dim_department d ON d.department_sk = h.department_sk WHERE d.department_sk IS NULL
UNION ALL SELECT 'Billing: orphan flag consistency', COUNT(*) FROM reporting.fact_billing_line WHERE (encounter_sk IS NULL) <> is_orphan_encounter
ORDER BY check_name;

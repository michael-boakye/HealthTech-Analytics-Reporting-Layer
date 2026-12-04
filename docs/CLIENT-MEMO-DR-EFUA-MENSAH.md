# Client Memo

**To:** Dr Efua Mensah  
**From:** HealthTech Analytics Reporting Layer Project Team  
**Date:** 4 December 2026  
**Subject:** Clinical Analytics Reporting Layer — Results and Recommendations

## Purpose and delivery

The project establishes a separate PostgreSQL reporting database populated from the clinical source through a read-only source connection. The clinical source is not modified by the reporting implementation.

The reporting layer provides four analytical queries:

1. Monthly encounter workload by specialty and visit type.
2. Diagnosis and procedure combinations.
3. Inpatient readmissions within 30 days.
4. Monthly billed revenue by specialty.

It includes a dimensional model, ETL process, relationship-integrity controls and source-level identifiers for traceability.

## Validation findings

The isolated scale test expanded the six operational source tables to three copies. The resulting dataset contained 416,064 encounters and 409,836 billing records.

The reporting load reconciled all encounter and billing rows. It retained 933 billing records with unresolved encounter references, flagged all 933 correctly and recorded zero orphan-classification mismatches.

The readmission analysis identified 6,861 readmitted eligible index encounters from 86,937, giving a rate of 7.89%. Specialty differences are signals for further investigation, not proof of care quality or causation.

Performance varied by workload. At scale, Q2 and the combined Q4 workload were faster in the reporting comparison; Q1 and Q3 were slower. The combined Q4 workload showed a 64.4% lower median SQL execution time. Targeted optimisation is therefore still required.

## Recommendations and limitations

Retain PostgreSQL as the core reporting technology. Its relational constraints, transactions and analytical SQL capabilities fit the current structured clinical and billing workload. A NoSQL platform is not justified by the requirements demonstrated in this project.

The source contains unresolved references and incomplete historical information. Provider department history records observed assignments; it does not fabricate historical change dates.

The current ETL is an initial-load process, not an automated incremental refresh service. Before recurring production use, define refresh and change-capture procedures, monitoring, recovery, operational ownership and source-data remediation.

**Recommendation:** proceed to a controlled operationalisation phase, prioritising refresh reliability, monitoring, source-data quality and targeted query optimisation.

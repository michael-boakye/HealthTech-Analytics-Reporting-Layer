# ADR-002: Dimensional Reporting Model

- Status: Accepted
- Date: 2026-12-04

## Context

The business requires repeatable analytical reporting across encounters, specialties, diagnoses, procedures, providers and billing.

The normalized clinical source is not the preferred structure for these recurring analytical questions.

## Decision

Use a dimensional reporting model with:

- Encounter-level fact table.
- Billing-line fact table.
- Patient, provider, specialty, department, date and visit-type dimensions.
- Encounter-diagnosis and encounter-procedure bridge tables.
- A separate provider department history table.

Use controlled unknown dimension members where source references cannot be resolved.

## Consequences

- Reporting queries use a consistent analytical model.
- Facts retain their intended grain.
- Many-to-many diagnosis and procedure relationships are preserved.
- ETL must maintain surrogate keys and reconcile source-to-target counts.
- Unknown members must remain distinguishable from known dimension records.

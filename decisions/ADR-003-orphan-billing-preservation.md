# ADR-003: Preserve Orphan Billing Records

- Status: Accepted
- Date: 2026-12-04

## Context

The source contains billing records whose encounter references cannot be resolved. Dropping these records would understate billing activity and compromise financial reconciliation.

## Decision

Preserve every billing record in `fact_billing_line`.

For a billing record without a matching encounter:

- Set `encounter_sk` to NULL.
- Set `is_orphan_encounter` to TRUE.
- Retain the billing amounts and other available source attributes.

Enforce the reporting-table rule that the orphan flag and encounter-key nullability agree.

## Consequences

- Billing totals can reconcile to the source, including orphan records.
- Analysts can distinguish linked billing from unresolved billing.
- Encounter-level analyses must account for orphan records explicitly.
- Orphan records must not be silently excluded from financial totals.

# ADR-001: Clinical Source Isolation

- Status: Accepted
- Date: 2026-12-04

## Context

The clinical database is an operational source and must not be exposed to reporting workloads or modified by the reporting implementation.

## Decision

Maintain a separate `healthtech_reporting` database. ETL reads from `clinical_source` using the restricted `de04_source_reader` account and writes to the reporting database using `de04_reporting_writer`.

The source transaction uses read-only, repeatable-read isolation.

## Consequences

- Reporting queries do not execute against the operational source.
- Source access is constrained by a dedicated read-only account.
- Reporting changes are isolated from clinical source structures and records.
- ETL must manage connections and transactions across two databases.
- Credentials and permissions must be maintained securely.

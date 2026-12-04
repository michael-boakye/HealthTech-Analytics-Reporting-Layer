# ADR-005: Isolated Three-Times Scale Validation

- Status: Accepted
- Date: 2026-12-04

## Context

The reporting implementation must be evaluated at increased data volume without modifying the original clinical source or compromising the original project environment.

## Decision

Use a separate PostgreSQL 16.15 scale-test container, separate persistent volume and separate reporting database.

Expand the six operational source tables to three times their supplied row counts while retaining static reference tables once.

Run a separate scale loader and reconcile reporting counts and orphan billing classification against the expanded source.

## Consequences

- Scale validation is isolated from the original clinical source.
- The original loader remains unchanged.
- The test contains 416,064 encounters, rather than the approximate 500,000 encounters in the engagement estimate.
- Results demonstrate performance at the tested scale, not at every possible production workload.
- Benchmark methodology and observed regressions must be documented honestly.

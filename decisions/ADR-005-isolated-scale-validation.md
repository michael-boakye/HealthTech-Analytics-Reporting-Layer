# ADR-005: Isolated Scale Validation

- Status: Accepted
- Date: 2026-12-04

## Context

The reporting implementation must be evaluated at increased data volume without modifying the original clinical source or compromising the original project environment.

The initial scale test contained 416,064 encounters, exactly three times the supplied baseline, but fell short of the engagement brief's approximate 500,000-encounter workload.

## Decision

Use a separate PostgreSQL 16.15 scale-test container, persistent volume, clinical source database, and reporting database. Preserve the original source and verified backups.

Correct the scale dataset to 500,001 encounters, approximately 3.61 times the supplied baseline of 138,688 encounters. Generate additional records by duplicating complete patient histories under new patient identifiers, retaining their encounter sequences and related diagnosis, procedure, and billing records. Keep static reference tables unchanged.

Use a separate scale loader. Validate source-to-reporting row counts, relationship integrity, orphan billing classification, and the four required business reports.

## Consequences

- Scale testing is isolated from the original project environment.
- The original clinical source is not used as the scale-generation target.
- The earlier 416,064-encounter test is superseded by the corrected 500,001-encounter dataset.
- The generated records preserve complete patient histories for controlled technical testing, but duplicate demographics and clinical/financial patterns. They do not represent real additional clinical activity.
- Performance results describe the tested workload and constrained environment; they do not guarantee performance under every production concurrency or availability scenario.
- Benchmark methodology, observed regressions, and limitations must be documented honestly.
- Historical provider department assignments cannot be inferred where effective-dated evidence is unavailable; the reporting history records the observed initial snapshot and explicitly discloses that limitation.

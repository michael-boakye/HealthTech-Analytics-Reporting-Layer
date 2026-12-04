# ADR-004: Provider Department History

- Status: Accepted
- Date: 2026-12-04

## Context

Provider department assignment can change over time. The available source provides a current snapshot but does not provide sufficient effective-dated evidence to reconstruct every historical assignment.

## Decision

Maintain `provider_department_history` for department assignment history.

Record the initial observed source snapshot with an explicit evidence statement that its historical effective date is unknown.

Do not invent historical start dates or claim that the snapshot proves past assignments.

Capture future department changes prospectively with effective dates and supporting evidence.

## Consequences

- The model supports future effective-dated department history.
- The initial snapshot remains distinguishable from verified historical records.
- Historical reporting must acknowledge periods for which evidence is unavailable.
- Reliable prospective change capture is required to improve historical completeness.

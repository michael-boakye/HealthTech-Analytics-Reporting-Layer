# NoSQL Technology Assessment for the HealthTech Reporting Layer

## 1. Assessment objective

This assessment considers whether a NoSQL database would be a better fit than PostgreSQL for the HealthTech clinical analytics reporting layer.

The decision is based on the actual data structures, integrity requirements, analytical questions, operating constraints and existing PostgreSQL environment.

## 2. Workload characteristics

The reporting workload contains structured clinical and financial records, including:

- Patients, providers, departments and specialties.
- Encounters, admission and discharge dates, and visit types.
- Encounter diagnoses and procedures.
- Billing lines, charges, payments and encounter references.
- Provider department assignments and their observed effective periods.

The four required analytical questions involve monthly specialty workload, diagnosis/procedure combinations, 30-day readmissions, and billed charges and recorded paid amounts by specialty and month.

These workloads require joins, grouping, date-based analysis, relationship integrity and reconciliation to source records.

## 3. PostgreSQL suitability

PostgreSQL is a strong fit for this workload because it provides:

- Relational constraints and foreign keys for valid reporting relationships.
- Transactions to keep reporting loads consistent.
- SQL joins, aggregations, date operations and window functions for the four analytical questions.
- Indexes and query-plan analysis for performance tuning.
- A separate reporting database that can be populated without modifying the clinical source.
- A mature, established platform already used by the source environment.

The implemented reporting model uses separate encounter and billing facts, dimensions, diagnosis and procedure bridges, and a provider department history table. This structure supports the required analytical grain and avoids joining unrelated fact tables in ways that could multiply measures.

The scale validation demonstrates that PostgreSQL could hold the expanded dataset and execute the tested reporting workloads under the project's constrained test environment. This is evidence about the tested workload, not a guarantee of production scalability. The benchmark results show that performance varies by question: Q2 and Q4 improved in the reporting layer, while Q1 and Q3 were slower than their source-query comparisons. The reporting model should therefore be retained with workload-specific tuning rather than described as universally faster.

## 4. Where NoSQL could be useful

A NoSQL technology could be appropriate for a separate workload if future requirements introduce substantial semi-structured or rapidly changing data, such as application telemetry, device events, or flexible document payloads.

That would be a separate architectural decision. It would require an identified workload, data ownership, retention rules, security controls, integration design and measurable performance requirements.

It would not remove the need for reliable relational reporting and reconciliation of the structured clinical and billing records.

## 5. Trade-offs

| Consideration | PostgreSQL | NoSQL |
|---|---|---|
| Structured clinical relationships | Strong relational fit | Depends on product and data model |
| Referential integrity | Native constraints and foreign keys | Often requires application-level controls or different modelling |
| Multi-table analytical SQL | Native joins and aggregation | Varies; may require denormalisation or additional processing |
| Flexible document structures | JSON/JSONB support | Often a strength |
| Existing source compatibility | Direct fit with current PostgreSQL environment | Adds another platform and integration path |
| Operational footprint | Existing platform and skills can be reused | Additional operations, monitoring and governance may be required |

## 6. Recommendation

Retain PostgreSQL as the core reporting platform.

For the current requirements and evaluated workload, adopting NoSQL would add another data platform without solving a demonstrated requirement that PostgreSQL cannot already address. The current workload is relational, requires traceable joins and financial reconciliation, and is already supported by the existing PostgreSQL environment.

Reconsider NoSQL only when a concrete semi-structured workload or other requirement justifies its additional operational and integration cost.

## 7. Decision

**Recommended core technology: PostgreSQL 16.**

This is a workload-based decision, not a claim that NoSQL databases are unsuitable in general.

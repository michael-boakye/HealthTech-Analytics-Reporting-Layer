# HealthTech Analytics Reporting Layer Engagement

## 1. Project overview

This project implements an isolated PostgreSQL analytics reporting layer for HealthTech. It transforms a normalized clinical source database into a dimensional reporting model to support operational and financial analysis.

The clinical source is treated as read-only. Reporting tables are created in a separate database, and ETL operations use restricted database accounts rather than the PostgreSQL administrator.

### Business questions

The reporting layer addresses four business questions:

1. How does monthly encounter workload vary by specialty and visit type?
2. Which diagnosis and procedure combinations occur together, and how frequently?
3. What proportion of eligible inpatient encounters are followed by another inpatient admission within 30 days?
4. How do billed charges and recorded paid amounts vary by specialty and month?

**Financial interpretation:** billed charges and recorded paid amounts are reported separately. Paid amounts should not automatically be interpreted as recognized revenue or cash collected.

## 2. Architecture

The solution uses two logically separate PostgreSQL databases:

| Database | Purpose |
|---|---|
| `clinical_source` | Read-only clinical source extract |
| `healthtech_reporting` | Dimensional reporting layer |

The reporting model contains:

- Patient, specialty, department, provider, visit-type and date dimensions.
- Encounter and billing fact tables.
- Encounter-diagnosis and encounter-procedure bridge tables.
- Provider-department history for observed department assignments.

The ETL process extracts source records in batches and loads the reporting database using restricted accounts.

### Database roles

| Role | Purpose |
|---|---|
| `de04_admin` | Database administration and controlled setup |
| `de04_source_reader` | Read-only access to the clinical source |
| `de04_reporting_writer` | Reporting database ETL access |

The source reader is configured with default read-only transactions. The reporting writer receives permissions on the reporting schema rather than unrestricted database administration privileges.

## 3. Technology

- PostgreSQL 16.15
- Docker Compose
- Python 3.12
- Psycopg 3
- SQL
- PowerShell for local execution

The PostgreSQL container is configured with a one-CPU limit and 1 GB memory limit.

## 4. Repository structure

```text
.
├── M04_Resources/
│   ├── data/
│   ├── schema.sql
│   └── load.sql
├── setup/
│   └── init_databases.sql
├── diagnosis/
│   ├── source_erd.mmd
│   └── evidence/
├── reporting/
│   ├── design/
│   │   ├── dimensional_model.md
│   │   └── erd.md
│   ├── etl/
│   │   ├── bootstrap_roles.py
│   │   ├── bootstrap_scale_validation_roles.py
│   │   ├── load_reporting.py
│   │   ├── load_reporting_scale_validation.py
│   │   ├── refresh_reporting.py
│   │   ├── sync_provider_department_history.py
│   │   └── test_connections.py
│   ├── sql/
│   │   ├── 01_create_reporting_schema.sql
│   │   ├── 04_relationship_integrity.sql
│   │   ├── generate_scale_validation_dataset.sql
│   │   ├── Q01_monthly_specialty_workload.sql
│   │   ├── Q02_diagnosis_procedure_combinations.sql
│   │   ├── Q03_30_day_readmissions.sql
│   │   └── Q04_revenue_by_specialty_month.sql
│   └── evidence/
├── decisions/
│   └── ADR-*.md
├── docs/
│   ├── project_notes.md
│   ├── scale_validation_and_performance.md
│   ├── nosql_assessment.md
│   ├── built_improvement.md
│   └── client_memo.md
├── compose.yaml
├── requirements.txt
├── .env.example
└── .gitignore
```

## 5. Fresh environment setup

These instructions are for a **new installation with a fresh Docker volume**. They are not instructions to rerun against an existing populated database.

### 5.1 Prerequisites

Install:

- Docker Desktop with Docker Compose.
- Git.
- PowerShell.

Clone the repository and open PowerShell in the project root.

### 5.2 Configure environment variables

Create a local environment file:

```powershell
Copy-Item .env.example .env
```

Edit `.env` and replace the administrator password with a strong, unique password.

Do not commit `.env`. The generated ETL passwords are written into this file by the role-bootstrap script.

### 5.3 Start PostgreSQL

```powershell
docker compose up -d db
```

Check the container:

```powershell
docker compose ps
```

Wait until the database reports healthy before continuing.

On first initialization, PostgreSQL creates `clinical_source` and executes `setup/init_databases.sql`, which creates `healthtech_reporting`.

**Important:** PostgreSQL initialization scripts run automatically only when the database volume is first initialized. They are not rerun on every container restart.

### 5.4 Initialize the clinical source

The supplied source schema and CSV files are located under `M04_Resources`.

First create the source tables:

```powershell
docker exec -w /workspace/M04_Resources healthtech-de04-postgres psql -U de04_admin -d clinical_source -v ON_ERROR_STOP=1 -f schema.sql
```

Then load the supplied source data:

```powershell
docker exec -w /workspace/M04_Resources healthtech-de04-postgres psql -U de04_admin -d clinical_source -v ON_ERROR_STOP=1 -f load.sql
```

The load script reports row counts for the source tables.

**Destructive-operation warning:** `M04_Resources/schema.sql` contains `DROP SCHEMA IF EXISTS clinical CASCADE`. Running it again removes and recreates the clinical schema. Only use it when intentionally initializing a fresh source database.

### 5.5 Create the Python environment

The tools container mounts the project at `/workspace`.

Create the virtual environment:

```powershell
docker compose --profile tools run --rm --entrypoint python tools -m venv /workspace/.venv
```

Install dependencies:

```powershell
docker compose --profile tools run --rm --entrypoint /workspace/.venv/bin/python tools -m pip install -r /workspace/requirements.txt
```

### 5.6 Create the reporting schema

Run the reporting schema SQL against the separate reporting database:

```powershell
Get-Content .\reporting\sql\01_create_reporting_schema.sql -Raw | docker exec -i healthtech-de04-postgres psql -U de04_admin -d healthtech_reporting -v ON_ERROR_STOP=1
```

This creates the reporting dimensions, facts, bridges, provider history table, indexes and integrity constraints.

### 5.7 Configure restricted ETL accounts

Run:

```powershell
docker compose --profile tools run --rm --entrypoint /workspace/.venv/bin/python tools /workspace/reporting/etl/bootstrap_roles.py
```

The script creates or updates the restricted ETL roles, configures their permissions and generates their passwords in `.env`.

It does not print the password values.

### 5.8 Validate connections

```powershell
docker compose --profile tools run --rm --entrypoint /workspace/.venv/bin/python tools /workspace/reporting/etl/test_connections.py
```

The validation checks that:

- The source connection uses `de04_source_reader`.
- The source transaction is read-only.
- Source encounters can be read.
- The reporting connection uses `de04_reporting_writer`.
- The reporting fact table is accessible.

### 5.9 Perform the initial reporting load

```powershell
docker compose --profile tools run --rm --entrypoint /workspace/.venv/bin/python tools /workspace/reporting/etl/load_reporting.py
```

The loader:

1. Connects to the clinical source using the restricted read-only account.
2. Connects to the reporting database using the restricted writer account.
3. Checks that all 11 reporting tables are empty.
4. Extracts and transforms source records in batches.
5. Loads dimensions, facts, bridges and initial provider-department history.
6. Validates expected row counts and orphan-billing reconciliation.
7. Commits only after the reconciliation checks pass.

The loader deliberately refuses to load over populated reporting tables. It is an initial-load operation, not a routine refresh operation.

## 6. Running the four business reports

Run each report from the project root.

### Q1 — Monthly specialty workload

```powershell
Get-Content .\reporting\sql\Q01_monthly_specialty_workload.sql -Raw | docker exec -i healthtech-de04-postgres psql -U de04_admin -d healthtech_reporting -v ON_ERROR_STOP=1
```

### Q2 — Diagnosis and procedure combinations

```powershell
Get-Content .\reporting\sql\Q02_diagnosis_procedure_combinations.sql -Raw | docker exec -i healthtech-de04-postgres psql -U de04_admin -d healthtech_reporting -v ON_ERROR_STOP=1
```

### Q3 — 30-day inpatient readmissions

```powershell
Get-Content .\reporting\sql\Q03_30_day_readmissions.sql -Raw | docker exec -i healthtech-de04-postgres psql -U de04_admin -d healthtech_reporting -v ON_ERROR_STOP=1
```

### Q4 — Charges and paid amounts by specialty and month

```powershell
Get-Content .\reporting\sql\Q04_revenue_by_specialty_month.sql -Raw | docker exec -i healthtech-de04-postgres psql -U de04_admin -d healthtech_reporting -v ON_ERROR_STOP=1
```

The SQL files are also available individually for inspection and execution in a PostgreSQL client.

## 7. Refresh and provider history

Two additional scripts support controlled provider-history validation:

- `reporting/etl/refresh_reporting.py`
- `reporting/etl/sync_provider_department_history.py`

The refresh script is explicitly restricted to:

`healthtech_reporting_migration_test`

The provider-history synchronization script is also restricted to that migration-test database.

These scripts should not be described or used as production refresh commands for `healthtech_reporting`.

Provider history records observed department assignments. Where the actual historical transfer date is unavailable, the evidence records the observation date and explicitly states that the actual effective date is unknown. It does not invent historical transfer dates.

## 8. Scale validation and performance

The project includes an isolated scale-validation environment and separate scale loader:

`reporting/etl/load_reporting_scale_validation.py`

The scale-test environment is separate from the baseline database. Its role bootstrap script is:

`reporting/etl/bootstrap_scale_validation_roles.py`

The original supplied source contained 138,688 encounters. The corrected scale dataset contains **500,001 encounters**, approximately 3.61 times the original baseline.

Additional records were generated by duplicating complete patient histories under new patient identifiers, with associated encounter, diagnosis, procedure and billing identifiers remapped. Static reference tables were retained once.

This is a controlled synthetic performance dataset. It preserves patient-history sequences for technical testing but duplicates demographics and clinical/financial patterns. It does not represent real additional clinical activity and must not be interpreted as actual growth in patient demand or revenue.

Scale validation and performance evidence are documented in:

- `docs/scale_validation_and_performance.md`
- `reporting/evidence/`

The corrected benchmark results are query-specific:

| Question | Source median | Reporting median | Reporting comparison |
|---|---:|---:|---:|
| Q01 | 2,108.362 ms | 4,155.476 ms | 97.1% slower |
| Q02 | 2,415.970 ms | 2,063.265 ms | 14.6% faster |
| Q03 | 1,261.837 ms | 2,148.828 ms | 70.3% slower |
| Q04 combined | 4,944.092 ms | 2,045.569 ms | 58.6% faster |

Q01 and Q02 use `EXPLAIN ANALYZE` execution timings. Source ran before reporting on every pass, so cache and execution-order bias may affect those comparisons.

Q03 aggregates 13 SQL statement timings per measured round, including preparation and reporting work. Q04 aggregates four SQL statement timings per round. Their source/reporting execution order was alternated. These aggregate timings are not directly comparable to the individual query timings for Q01 and Q02.

The results are mixed: Q02 and Q04 were faster on the reporting implementation, while Q01 and Q03 were slower. The benchmarks do not establish a universal reporting-layer speed advantage or measure end-to-end ETL refresh and application response times.

Earlier 416,064-encounter scale results and their benchmark logs are historical evidence only. They must not be presented as the final scale test.
## 9. Data-quality and analytical considerations

The reporting design preserves and exposes source-data limitations rather than silently discarding all problematic records.

Examples include:

- Missing source relationships.
- Unmatched patient, provider and department references.
- Billing records without matching encounters.
- Missing and reversed encounter dates.
- Inconsistent source classifications.
- Provider department history that is only recoverable from observed snapshots.

Orphan billing rows are retained in the reporting fact table with their source billing identifiers and without a fabricated encounter relationship.

Readmission results use an explicit eligibility definition and should be interpreted as an analytical signal, not proof of causation or care quality.

Diagnosis-procedure combinations describe observed associations, not clinical appropriateness or causality.

## 10. Technical decisions and deliverables

The `decisions/` directory contains the architecture decision records.

The `diagnosis/` directory contains source diagnosis evidence and the source ERD.

The `reporting/design/` directory contains the reporting ERD and dimensional-model documentation.

The `reporting/evidence/` directory contains reporting validation and performance evidence.

The `docs/` directory contains:

- Project notes.
- Scale validation and performance assessment.
- NoSQL/storage assessment.
- Built improvement explanation.
- Client memo.

These documents should be read alongside the SQL implementation and supporting evidence.

## 11. Security and operational safeguards

- Keep `.env` out of version control.
- Do not expose database passwords in logs, screenshots or submitted documentation.
- Keep the clinical source isolated from reporting writes.
- Use restricted ETL accounts for data movement.
- Do not rerun destructive source-schema initialization against an existing database.
- Do not rerun the initial reporting loader against populated tables.
- Keep scale and migration tests isolated from the baseline reporting environment.
- Preserve the evidence files that support the reported validation and performance results.

## 12. Stopping the environment

Stop the containers without deleting the database volume:

```powershell
docker compose down
```

The named PostgreSQL volume is retained.

**Do not use `docker compose down -v` unless intentionally deleting the local database volume and all database contents.**

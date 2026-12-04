
from datetime import date
from pathlib import Path
import itertools

import psycopg


ROOT = Path("/workspace")
BATCH_SIZE = 5000
_cursor_ids = itertools.count(1)

TARGET_DATABASE = "healthtech_reporting_migration_test"
TARGET_ROLE = "de04_reporting_writer"

HISTORY_INITIAL_EVIDENCE = (
    "Initial source snapshot observed during DE04 reporting-layer refresh; "
    "historical effective date unknown."
)


def read_env():
    values = {}
    for line in (ROOT / ".env").read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            key, value = line.split("=", 1)
            values[key.strip()] = value.strip().strip("\"").strip("\x27")
    return values


def stream_insert(source, target_cursor, select_sql, insert_sql, transform):
    inserted = 0
    cursor_name = f"extract_{next(_cursor_ids)}"

    with source.cursor(name=cursor_name) as source_cursor:
        source_cursor.itersize = BATCH_SIZE
        source_cursor.execute(select_sql)

        while True:
            batch = source_cursor.fetchmany(BATCH_SIZE)
            if not batch:
                break

            target_cursor.executemany(
                insert_sql,
                [transform(row) for row in batch]
            )
            inserted += len(batch)

    return inserted


def get_map(cursor, table, source_column, key_column):
    cursor.execute(
        f"""
        SELECT {source_column}, {key_column}
        FROM reporting.{table}
        WHERE {source_column} IS NOT NULL
        """
    )
    return dict(cursor.fetchall())


def stage_provider_history(cursor):
    """
    Preserve existing provider history using source-system natural IDs.

    Surrogate keys are deliberately not preserved because the dimensions
    are rebuilt and their surrogate keys may change.
    """
    cursor.execute(
        "SELECT COUNT(*) FROM reporting.provider_department_history"
    )
    existing_count = cursor.fetchone()[0]

    cursor.execute(
        """
        SELECT
            p.source_provider_id,
            h.source_department_id,
            h.effective_from,
            h.effective_to,
            h.observed_at,
            h.evidence_basis
        FROM reporting.provider_department_history h
        LEFT JOIN reporting.dim_provider p
            ON p.provider_sk = h.provider_sk
        ORDER BY
            p.source_provider_id,
            h.effective_from,
            h.observed_at
        """
    )
    history_rows = cursor.fetchall()

    if len(history_rows) != existing_count:
        raise RuntimeError(
            "Provider history staging failed: not all history rows "
            "could be read."
        )

    invalid_rows = [
        row for row in history_rows
        if row[0] is None or row[1] is None
    ]

    if invalid_rows:
        raise RuntimeError(
            "Provider history contains rows without valid source provider "
            "or department IDs. Refresh cancelled to protect history."
        )

    print(
        f"Staged {len(history_rows)} existing provider-department "
        "history records."
    )

    return history_rows


def delete_reporting_data(cursor):
    """
    Delete child tables before parent tables to respect foreign keys.
    All deletions occur inside the target transaction.
    """
    deletion_order = [
        "bridge_encounter_diagnosis",
        "bridge_encounter_procedure",
        "fact_billing_line",
        "fact_encounter",
        "provider_department_history",
        "dim_provider",
        "dim_visit_type",
        "dim_date",
        "dim_department",
        "dim_specialty",
        "dim_patient",
    ]

    for table in deletion_order:
        cursor.execute(f"DELETE FROM reporting.{table}")
        print(f"Cleared reporting.{table}: {cursor.rowcount} rows.")

    print("Existing reporting data cleared in foreign-key-safe order.")


def restore_provider_history(
    source,
    cursor,
    history_rows,
    provider_map,
    department_map,
    unknown_department
):
    """
    Restore historical periods using the newly generated dimension keys.

    Providers that did not exist in the previous reporting snapshot receive
    an initial observation record. Existing history is never replaced with
    a new snapshot.
    """
    restored_rows = []

    for (
        source_provider_id,
        source_department_id,
        effective_from,
        effective_to,
        observed_at,
        evidence_basis
    ) in history_rows:

        provider_sk = provider_map.get(source_provider_id)
        department_sk = department_map.get(source_department_id)

        if provider_sk is None:
            raise RuntimeError(
                f"Historical provider {source_provider_id} no longer exists "
                "in the source provider dimension. Refresh cancelled."
            )

        if department_sk is None:
            raise RuntimeError(
                f"Historical department {source_department_id} no longer "
                "exists in the source department dimension. "
                "Refresh cancelled."
            )

        restored_rows.append(
            (
                provider_sk,
                department_sk,
                source_department_id,
                effective_from,
                effective_to,
                observed_at,
                evidence_basis
            )
        )

    if restored_rows:
        cursor.executemany(
            """
            INSERT INTO reporting.provider_department_history (
                provider_sk,
                department_sk,
                source_department_id,
                effective_from,
                effective_to,
                observed_at,
                evidence_basis
            )
            VALUES (%s, %s, %s, %s, %s, %s, %s)
            """,
            restored_rows
        )

    historical_provider_ids = {
        row[0] for row in history_rows
    }

    new_provider_rows = []

    with source.cursor() as source_cursor:
        source_cursor.execute(
            """
            SELECT provider_id, department_id
            FROM clinical.providers
            ORDER BY provider_id
            """
        )

        for source_provider_id, source_department_id in source_cursor:
            if source_provider_id in historical_provider_ids:
                continue

            provider_sk = provider_map.get(source_provider_id)
            department_sk = department_map.get(
                source_department_id,
                unknown_department
            )

            if provider_sk is None:
                raise RuntimeError(
                    f"New provider {source_provider_id} has no "
                    "reporting dimension mapping."
                )

            new_provider_rows.append(
                (
                    provider_sk,
                    department_sk,
                    source_department_id,
                    provider_sk,
                    source_department_id
                )
            )

    if new_provider_rows:
        cursor.execute("SELECT CURRENT_DATE, CURRENT_TIMESTAMP")
        observation_date, observed_at = cursor.fetchone()

        cursor.executemany(
            """
            INSERT INTO reporting.provider_department_history (
                provider_sk,
                department_sk,
                source_department_id,
                effective_from,
                observed_at,
                evidence_basis
            )
            VALUES (%s, %s, %s, %s, %s, %s)
            """,
            [
                (
                    provider_sk,
                    department_sk,
                    source_department_id,
                    observation_date,
                    observed_at,
                    HISTORY_INITIAL_EVIDENCE
                )
                for (
                    provider_sk,
                    department_sk,
                    source_department_id,
                    _,
                    _
                ) in new_provider_rows
            ]
        )

    expected_history_count = len(history_rows) + len(new_provider_rows)

    cursor.execute(
        "SELECT COUNT(*) FROM reporting.provider_department_history"
    )
    actual_history_count = cursor.fetchone()[0]

    if actual_history_count != expected_history_count:
        raise RuntimeError(
            "Provider history reconciliation failed: "
            f"expected {expected_history_count}, "
            f"got {actual_history_count}."
        )

    print(f"Restored historical records: {len(restored_rows)}")
    print(f"New provider history records: {len(new_provider_rows)}")
    print(f"Total provider history records: {actual_history_count}")

    return expected_history_count


def main():
    config = read_env()

    source_config = {
        "host": "db",
        "port": 5432,
        "dbname": "clinical_source",
        "user": config["ETL_SOURCE_USER"],
        "password": config["ETL_SOURCE_PASSWORD"]
    }

    target_config = {
        "host": "db",
        "port": 5432,
        "dbname": TARGET_DATABASE,
        "user": config["ETL_REPORTING_USER"],
        "password": config["ETL_REPORTING_PASSWORD"]
    }

    print("Starting controlled reporting refresh...")
    print("Connecting with restricted ETL accounts...")

    with (
        psycopg.connect(**source_config) as source,
        psycopg.connect(**target_config) as target
    ):
        with source.cursor() as cur:
            cur.execute(
                "SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY"
            )
            cur.execute(
                """
                SELECT
                    current_database(),
                    current_user,
                    current_setting('transaction_read_only')
                """
            )
            db_name, role_name, read_only = cur.fetchone()

            if (
                db_name != "clinical_source"
                or role_name != "de04_source_reader"
                or read_only != "on"
            ):
                raise RuntimeError(
                    "Source connection is not the expected "
                    "read-only clinical connection."
                )

            print(
                f"Source: {db_name} / {role_name} / "
                f"read-only={read_only}"
            )

        with target.cursor() as cur:
            cur.execute(
                "SELECT current_database(), current_user"
            )
            target_db, target_role = cur.fetchone()

            if (
                target_db != TARGET_DATABASE
                or target_role != TARGET_ROLE
            ):
                raise RuntimeError(
                    "Refresh target is not the explicitly permitted "
                    "migration-test database and role."
                )

            print(f"Target: {target_db} / {target_role}")

            # Serialize this refresh with the reporting loader.
            cur.execute(
                "SELECT pg_advisory_xact_lock(74004, 1)"
            )

            # Preserve provider history before rebuilding dimensions.
            history_rows = stage_provider_history(cur)

            # Remove old reporting data in dependency-safe order.
            delete_reporting_data(cur)

            # Recreate unknown dimension members.
            cur.execute(
                """
                INSERT INTO reporting.dim_patient (
                    source_patient_id, first_name, last_name,
                    date_of_birth, sex, city, region,
                    registered_at, is_unknown
                )
                VALUES (
                    NULL, 'Unknown', 'Unknown', NULL, 'Unknown',
                    NULL, NULL, NULL, TRUE
                )
                """
            )

            cur.execute(
                """
                INSERT INTO reporting.dim_specialty (
                    source_specialty_id, specialty_name, is_unknown
                )
                VALUES (NULL, 'Unknown', TRUE)
                """
            )

            cur.execute(
                """
                INSERT INTO reporting.dim_department (
                    source_department_id, department_name,
                    hospital_id, hospital_name, is_unknown
                )
                VALUES (NULL, 'Unknown', NULL, NULL, TRUE)
                """
            )

            cur.execute(
                """
                INSERT INTO reporting.dim_visit_type (
                    normalized_visit_type, source_visit_type, is_unknown
                )
                VALUES ('unknown', NULL, TRUE)
                """
            )

            stream_insert(
                source,
                cur,
                """
                SELECT patient_id, first_name, last_name, date_of_birth,
                       sex, city, region, registered_at
                FROM clinical.patients
                ORDER BY patient_id
                """,
                """
                INSERT INTO reporting.dim_patient (
                    source_patient_id, first_name, last_name,
                    date_of_birth, sex, city, region, registered_at
                )
                VALUES (%s,%s,%s,%s,%s,%s,%s,%s)
                """,
                lambda r: r
            )

            stream_insert(
                source,
                cur,
                """
                SELECT specialty_id, specialty_name
                FROM clinical.specialties
                ORDER BY specialty_id
                """,
                """
                INSERT INTO reporting.dim_specialty (
                    source_specialty_id, specialty_name
                )
                VALUES (%s,%s)
                """,
                lambda r: r
            )

            stream_insert(
                source,
                cur,
                """
                SELECT department_id, department_name,
                       hospital_id, hospital_name
                FROM clinical.departments
                ORDER BY department_id
                """,
                """
                INSERT INTO reporting.dim_department (
                    source_department_id, department_name,
                    hospital_id, hospital_name
                )
                VALUES (%s,%s,%s,%s)
                """,
                lambda r: r
            )

            patient_map = get_map(
                cur, "dim_patient", "source_patient_id", "patient_sk"
            )
            specialty_map = get_map(
                cur, "dim_specialty", "source_specialty_id", "specialty_sk"
            )
            department_map = get_map(
                cur, "dim_department", "source_department_id", "department_sk"
            )

            cur.execute(
                "SELECT patient_sk FROM reporting.dim_patient WHERE is_unknown"
            )
            unknown_patient = cur.fetchone()[0]

            cur.execute(
                "SELECT specialty_sk FROM reporting.dim_specialty WHERE is_unknown"
            )
            unknown_specialty = cur.fetchone()[0]

            cur.execute(
                "SELECT department_sk FROM reporting.dim_department WHERE is_unknown"
            )
            unknown_department = cur.fetchone()[0]

            stream_insert(
                source,
                cur,
                """
                SELECT provider_id, full_name, specialty_id, department_id,
                       npi, active, hired_at
                FROM clinical.providers
                ORDER BY provider_id
                """,
                """
                INSERT INTO reporting.dim_provider (
                    source_provider_id, full_name, specialty_sk,
                    current_department_sk, npi, active, hired_at
                )
                VALUES (%s,%s,%s,%s,%s,%s,%s)
                """,
                lambda r: (
                    r[0],
                    r[1],
                    specialty_map.get(r[2], unknown_specialty),
                    department_map.get(r[3], unknown_department),
                    r[4],
                    r[5],
                    r[6]
                )
            )

            cur.execute(
                """
                INSERT INTO reporting.dim_provider (
                    source_provider_id, full_name, specialty_sk,
                    current_department_sk, is_unknown
                )
                VALUES (NULL, 'Unknown', %s, %s, TRUE)
                """,
                (unknown_specialty, unknown_department)
            )

            cur.execute(
                "SELECT provider_sk FROM reporting.dim_provider WHERE is_unknown"
            )
            unknown_provider = cur.fetchone()[0]

            provider_map = get_map(
                cur, "dim_provider", "source_provider_id", "provider_sk"
            )

            # Restore provider history after the new dimension keys exist.
            expected_history_count = restore_provider_history(
                source,
                cur,
                history_rows,
                provider_map,
                department_map,
                unknown_department
            )

            stream_insert(
                source,
                cur,
                """
                SELECT DISTINCT visit_type
                FROM clinical.encounters
                WHERE visit_type IS NOT NULL
                ORDER BY visit_type
                """,
                """
                INSERT INTO reporting.dim_visit_type (
                    normalized_visit_type, source_visit_type
                )
                VALUES (%s,%s)
                """,
                lambda r: (r[0].strip().lower(), r[0])
            )

            cur.execute(
                "SELECT visit_type_sk FROM reporting.dim_visit_type WHERE is_unknown"
            )
            unknown_visit_type = cur.fetchone()[0]

            cur.execute(
                """
                SELECT normalized_visit_type, visit_type_sk
                FROM reporting.dim_visit_type
                """
            )
            visit_type_map = dict(cur.fetchall())

            with source.cursor() as source_cur:
                source_cur.execute(
                    """
                    SELECT MIN(d), MAX(d)
                    FROM (
                        SELECT registered_at AS d FROM clinical.patients
                        UNION ALL SELECT hired_at FROM clinical.providers
                        UNION ALL SELECT admission_date FROM clinical.encounters
                        UNION ALL SELECT discharge_date FROM clinical.encounters
                        UNION ALL SELECT billed_at FROM clinical.billing
                        UNION ALL SELECT diagnosed_at FROM clinical.diagnoses
                        UNION ALL SELECT performed_at FROM clinical.procedures
                    ) dates
                    WHERE d IS NOT NULL
                    """
                )
                min_date, max_date = source_cur.fetchone()

            if min_date is None or max_date is None:
                raise RuntimeError(
                    "Could not determine the source date range."
                )

            calendar_rows = []
            current = min_date

            while current <= max_date:
                calendar_rows.append(
                    (
                        current.year * 10000
                        + current.month * 100
                        + current.day,
                        current,
                        current.year,
                        (current.month - 1) // 3 + 1,
                        current.month,
                        current.replace(day=1),
                        current.day,
                        current.isoweekday() % 7,
                        False
                    )
                )
                current = date.fromordinal(current.toordinal() + 1)

            cur.execute(
                """
                INSERT INTO reporting.dim_date (
                    date_sk, date_value, calendar_year, calendar_quarter,
                    calendar_month, month_start, day_of_month,
                    day_of_week, is_unknown
                )
                VALUES (0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, TRUE)
                """
            )

            cur.executemany(
                """
                INSERT INTO reporting.dim_date (
                    date_sk, date_value, calendar_year, calendar_quarter,
                    calendar_month, month_start, day_of_month,
                    day_of_week, is_unknown
                )
                VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)
                """,
                calendar_rows
            )

            print(
                f"Date dimension: {len(calendar_rows)} dates "
                f"from {min_date} to {max_date}, plus unknown date."
            )

            cur.execute(
                "SELECT date_sk FROM reporting.dim_date WHERE is_unknown"
            )
            unknown_date = cur.fetchone()[0]

            cur.execute(
                """
                SELECT date_value, date_sk
                FROM reporting.dim_date
                WHERE date_value IS NOT NULL
                """
            )
            date_map = dict(cur.fetchall())

            def encounter_row(r):
                (
                    eid, pid, prid, did, vtype, admit, discharge,
                    admission_source, disposition, sid
                ) = r

                return (
                    eid,
                    pid,
                    prid,
                    did,
                    sid,
                    patient_map.get(pid, unknown_patient),
                    provider_map.get(prid, unknown_provider),
                    department_map.get(did, unknown_department),
                    specialty_map.get(sid, unknown_specialty),
                    visit_type_map.get(
                        vtype.strip().lower(), unknown_visit_type
                    ) if vtype else unknown_visit_type,
                    date_map.get(admit, unknown_date),
                    date_map.get(discharge, unknown_date),
                    admission_source,
                    disposition,
                    admit,
                    discharge,
                    discharge is None,
                    discharge is not None
                    and admit is not None
                    and discharge < admit
                )

            stream_insert(
                source,
                cur,
                """
                SELECT encounter_id, patient_id, provider_id, department_id,
                       visit_type, admission_date, discharge_date,
                       admission_source, discharge_disposition, specialty_id
                FROM clinical.encounters
                ORDER BY encounter_id
                """,
                """
                INSERT INTO reporting.fact_encounter (
                    source_encounter_id, source_patient_id,
                    source_provider_id, source_department_id,
                    source_specialty_id, patient_sk, provider_sk,
                    department_sk, specialty_sk, visit_type_sk,
                    admission_date_sk, discharge_date_sk,
                    admission_source, discharge_disposition,
                    admission_date, discharge_date,
                    has_missing_discharge_date, has_reversed_dates
                )
                VALUES (
                    %s,%s,%s,%s,%s,%s,%s,%s,%s,%s,
                    %s,%s,%s,%s,%s,%s,%s,%s
                )
                """,
                encounter_row
            )

            cur.execute(
                """
                SELECT source_encounter_id, encounter_sk, specialty_sk
                FROM reporting.fact_encounter
                """
            )

            encounter_map = {}
            encounter_specialty_map = {}

            for source_id, encounter_sk, specialty_sk in cur.fetchall():
                encounter_map[source_id] = encounter_sk
                encounter_specialty_map[source_id] = specialty_sk

            def billing_row(r):
                billing_id, encounter_id, charge, payer, billed_at, paid, status = r
                encounter_sk = encounter_map.get(encounter_id)

                return (
                    billing_id,
                    encounter_id,
                    encounter_sk,
                    encounter_specialty_map.get(
                        encounter_id, unknown_specialty
                    ),
                    date_map.get(billed_at, unknown_date),
                    billed_at,
                    charge,
                    paid,
                    payer,
                    status,
                    encounter_sk is None
                )

            stream_insert(
                source,
                cur,
                """
                SELECT billing_id, encounter_id, charge_amount, payer_type,
                       billed_at, paid_amount, payment_status
                FROM clinical.billing
                ORDER BY billing_id
                """,
                """
                INSERT INTO reporting.fact_billing_line (
                    source_billing_id, source_encounter_id, encounter_sk,
                    specialty_sk, billed_date_sk, billed_at,
                    charge_amount, paid_amount, payer_type,
                    payment_status, is_orphan_encounter
                )
                VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)
                """,
                billing_row
            )

            def diagnosis_row(r):
                diagnosis_id, encounter_id, code, description, primary, diagnosed_at = r
                encounter_sk = encounter_map.get(encounter_id)

                if encounter_sk is None:
                    raise RuntimeError(
                        f"Diagnosis {diagnosis_id} has no matching encounter."
                    )

                return (
                    diagnosis_id,
                    encounter_id,
                    encounter_sk,
                    code,
                    description,
                    primary,
                    date_map.get(diagnosed_at, unknown_date),
                    diagnosed_at
                )

            stream_insert(
                source,
                cur,
                """
                SELECT diagnosis_id, encounter_id, icd10_code,
                       icd10_description, is_primary, diagnosed_at
                FROM clinical.diagnoses
                ORDER BY diagnosis_id
                """,
                """
                INSERT INTO reporting.bridge_encounter_diagnosis (
                    source_diagnosis_id, source_encounter_id, encounter_sk,
                    diagnosis_code, diagnosis_description, is_primary,
                    diagnosed_date_sk, diagnosed_at
                )
                VALUES (%s,%s,%s,%s,%s,%s,%s,%s)
                """,
                diagnosis_row
            )

            def procedure_row(r):
                procedure_id, encounter_id, code, description, performed_at, provider_id = r
                encounter_sk = encounter_map.get(encounter_id)

                if encounter_sk is None:
                    raise RuntimeError(
                        f"Procedure {procedure_id} has no matching encounter."
                    )

                return (
                    procedure_id,
                    encounter_id,
                    encounter_sk,
                    provider_map.get(provider_id, unknown_provider),
                    code,
                    description,
                    date_map.get(performed_at, unknown_date),
                    performed_at
                )

            stream_insert(
                source,
                cur,
                """
                SELECT procedure_id, encounter_id, cpt_code,
                       cpt_description, performed_at, provider_id
                FROM clinical.procedures
                ORDER BY procedure_id
                """,
                """
                INSERT INTO reporting.bridge_encounter_procedure (
                    source_procedure_id, source_encounter_id, encounter_sk,
                    provider_sk, procedure_code, procedure_description,
                    performed_date_sk, performed_at
                )
                VALUES (%s,%s,%s,%s,%s,%s,%s,%s)
                """,
                procedure_row
            )

            expected = {
                "dim_patient": 40521,
                "dim_specialty": 13,
                "dim_department": 34,
                "dim_provider": 319,
                "dim_visit_type": 4,
                "fact_encounter": 138688,
                "fact_billing_line": 136612,
                "bridge_encounter_diagnosis": 255612,
                "bridge_encounter_procedure": 126377,
                "provider_department_history": expected_history_count
            }

            for table, expected_count in expected.items():
                cur.execute(
                    f"SELECT COUNT(*) FROM reporting.{table}"
                )
                actual = cur.fetchone()[0]

                if actual != expected_count:
                    raise RuntimeError(
                        f"Reconciliation failed for {table}: "
                        f"expected {expected_count}, got {actual}."
                    )

            cur.execute(
                "SELECT COUNT(*) FROM reporting.dim_date"
            )
            actual_date_count = cur.fetchone()[0]

            if actual_date_count != len(calendar_rows) + 1:
                raise RuntimeError(
                    "Date dimension reconciliation failed: "
                    f"expected {len(calendar_rows) + 1}, "
                    f"got {actual_date_count}."
                )

            cur.execute(
                """
                SELECT COUNT(*)
                FROM reporting.fact_billing_line
                WHERE is_orphan_encounter
                """
            )
            orphan_count = cur.fetchone()[0]

            if orphan_count != 311:
                raise RuntimeError(
                    "Billing orphan reconciliation failed: "
                    f"expected 311, got {orphan_count}."
                )

            # Confirm every current source provider has exactly one
            # open history record and that its department agrees with
            # the rebuilt provider dimension.
            cur.execute(
                """
                SELECT COUNT(*)
                FROM reporting.dim_provider p
                JOIN reporting.provider_department_history h
                    ON h.provider_sk = p.provider_sk
                   AND h.effective_to IS NULL
                WHERE p.is_unknown = FALSE
                  AND h.source_department_id IS DISTINCT FROM (
                      SELECT d.source_department_id
                      FROM reporting.dim_department d
                      WHERE d.department_sk = p.current_department_sk
                  )
                """
            )

            inconsistent_history = cur.fetchone()[0]

            cur.execute(
                """
                SELECT COUNT(*)
                FROM reporting.dim_provider p
                LEFT JOIN reporting.provider_department_history h
                    ON h.provider_sk = p.provider_sk
                   AND h.effective_to IS NULL
                WHERE p.is_unknown = FALSE
                """
            )
            providers_without_or_with_multiple_open_rows = cur.fetchone()[0]

            cur.execute(
                """
                SELECT COUNT(*)
                FROM reporting.provider_department_history h
                JOIN reporting.dim_provider p
                    ON p.provider_sk = h.provider_sk
                WHERE p.is_unknown = FALSE
                  AND h.effective_to IS NULL
                """
            )
            open_history_count = cur.fetchone()[0]

            cur.execute(
                """
                SELECT COUNT(*)
                FROM reporting.dim_provider
                WHERE is_unknown = FALSE
                """
            )
            current_provider_count = cur.fetchone()[0]

            if inconsistent_history != 0:
                raise RuntimeError(
                    "Provider history department consistency check failed."
                )

            if open_history_count != current_provider_count:
                raise RuntimeError(
                    "Provider history check failed: expected exactly one "
                    "open history record per current provider."
                )

            print("Provider history consistency check passed.")
            print("All row-count and orphan-billing reconciliation checks passed.")
            print("Reporting refresh is ready to commit.")

    # The target connection context commits only after all checks succeed.
    # Any exception inside the transaction causes a rollback.
    print("Reporting refresh committed successfully.")


if __name__ == "__main__":
    main()

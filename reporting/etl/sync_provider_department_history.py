
import os
from pathlib import Path

import psycopg


# Resolve the project root from:
# reporting/etl/sync_provider_department_history.py
ROOT = Path(__file__).resolve().parents[2]

# This first validation run is restricted to the disposable test database.
TARGET_DB = "healthtech_reporting_migration_test"
ALLOWED_TARGETS = {
    "healthtech_reporting_migration_test",
}

DB_HOST = "db"
DB_PORT = 5432


def read_env():
    """Read project credentials without printing secret values."""
    env_path = ROOT / ".env"

    if not env_path.is_file():
        raise FileNotFoundError(f"Environment file not found: {env_path}")

    values = {}

    for line in env_path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()

        if not line or line.startswith("#") or "=" not in line:
            continue

        key, value = line.split("=", 1)
        values[key.strip()] = value.strip().strip('"').strip("'")

    return values


def require_env(config, key):
    """Require a non-empty environment setting."""
    value = config.get(key)

    if not value:
        raise RuntimeError(f"Required .env setting is missing: {key}")

    return value


def main():
    config = read_env()

    target_db = TARGET_DB

    # Explicit target protection.
    if target_db not in ALLOWED_TARGETS:
        raise RuntimeError(
            f"Target database is not allowed: {target_db}"
        )

    source_config = {
        "host": DB_HOST,
        "port": DB_PORT,
        "dbname": "clinical_source",
        "user": require_env(config, "ETL_SOURCE_USER"),
        "password": require_env(config, "ETL_SOURCE_PASSWORD"),
        "connect_timeout": 10,
    }

    target_config = {
        "host": DB_HOST,
        "port": DB_PORT,
        "dbname": target_db,
        "user": require_env(config, "ETL_REPORTING_USER"),
        "password": require_env(config, "ETL_REPORTING_PASSWORD"),
        "connect_timeout": 10,
    }

    # ---------------------------------------------------------
    # 1. Read source assignments using a read-only transaction.
    # ---------------------------------------------------------

    with psycopg.connect(**source_config) as source:
        with source.cursor() as src:
            src.execute(
                "SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY"
            )

            src.execute(
                """
                SELECT current_database(),
                       current_user,
                       current_setting('transaction_read_only')
                """
            )

            source_db, source_role, read_only = src.fetchone()

            if (
                source_db != "clinical_source"
                or source_role != "de04_source_reader"
                or read_only != "on"
            ):
                raise RuntimeError(
                    "Source connection safety check failed. "
                    "Expected clinical_source, de04_source_reader, "
                    "and a read-only transaction."
                )

            src.execute(
                """
                SELECT provider_id, department_id
                FROM clinical.providers
                ORDER BY provider_id
                """
            )

            source_assignments = src.fetchall()

            src.execute(
                "SELECT CURRENT_DATE, CURRENT_TIMESTAMP"
            )

            observation_date, observed_at = src.fetchone()

    # ---------------------------------------------------------
    # 2. Synchronise observations into the isolated test DB.
    # ---------------------------------------------------------

    inserted = 0
    changed = 0
    unchanged = 0
    provider_updates = 0

    with psycopg.connect(**target_config) as target:
        with target.cursor() as cur:

            cur.execute(
                "SELECT current_database(), current_user"
            )

            actual_db, actual_role = cur.fetchone()

            if (
                actual_db != target_db
                or actual_role != "de04_reporting_writer"
            ):
                raise RuntimeError(
                    "Target connection safety check failed. "
                    "Expected the migration-test database and "
                    "de04_reporting_writer."
                )

            # Prevent overlapping synchronisation transactions.
            cur.execute(
                "SELECT pg_advisory_xact_lock(74004, 2)"
            )

            # Map source provider IDs to reporting surrogate keys.
            cur.execute(
                """
                SELECT source_provider_id, provider_sk
                FROM reporting.dim_provider
                WHERE source_provider_id IS NOT NULL
                """
            )

            provider_map = dict(cur.fetchall())

            # Map source department IDs to reporting surrogate keys.
            cur.execute(
                """
                SELECT source_department_id, department_sk
                FROM reporting.dim_department
                """
            )

            department_map = dict(cur.fetchall())

            unknown_department = department_map.get(None)

            if unknown_department is None:
                raise RuntimeError(
                    "Unknown department member is missing "
                    "from reporting.dim_department."
                )

            # Retrieve each provider's currently open history row.
            cur.execute(
                """
                SELECT
                    h.provider_sk,
                    h.provider_department_history_sk,
                    h.source_department_id,
                    h.department_sk
                FROM reporting.provider_department_history h
                WHERE h.effective_to IS NULL
                """
            )

            current_history = {
                provider_sk: (
                    history_sk,
                    source_department_id,
                    department_sk,
                )
                for (
                    provider_sk,
                    history_sk,
                    source_department_id,
                    department_sk,
                ) in cur.fetchall()
            }

            source_provider_ids = {
                provider_id
                for provider_id, _ in source_assignments
            }

            # Protect against incomplete or unexpected source mappings.
            if len(source_provider_ids) != len(source_assignments):
                raise RuntimeError(
                    "Duplicate provider IDs found in source assignments."
                )

            for source_provider_id, source_department_id in source_assignments:

                provider_sk = provider_map.get(source_provider_id)

                if provider_sk is None:
                    raise RuntimeError(
                        f"Provider {source_provider_id} is missing "
                        "from reporting.dim_provider."
                    )

                department_sk = department_map.get(
                    source_department_id,
                    unknown_department,
                )

                current = current_history.get(provider_sk)

                # Case A: No history exists yet.
                if current is None:

                    cur.execute(
                        """
                        INSERT INTO reporting.provider_department_history
                        (
                            provider_sk,
                            department_sk,
                            source_department_id,
                            effective_from,
                            observed_at,
                            evidence_basis
                        )
                        VALUES (%s, %s, %s, %s, %s, %s)
                        """,
                        (
                            provider_sk,
                            department_sk,
                            source_department_id,
                            observation_date,
                            observed_at,
                            (
                                "First assignment observed by the prospective "
                                "history synchronisation; actual historical "
                                "effective date unknown."
                            ),
                        ),
                    )

                    inserted += 1

                else:
                    (
                        history_sk,
                        old_source_department_id,
                        old_department_sk,
                    ) = current

                    # Case B: The source assignment or stored
                    # surrogate mapping has changed.
                    if (
                        old_source_department_id != source_department_id
                        or old_department_sk != department_sk
                    ):

                        cur.execute(
                            """
                            UPDATE reporting.provider_department_history
                            SET effective_to = %s
                            WHERE provider_department_history_sk = %s
                              AND effective_to IS NULL
                            """,
                            (
                                observation_date,
                                history_sk,
                            ),
                        )

                        if cur.rowcount != 1:
                            raise RuntimeError(
                                "Could not close exactly one current "
                                f"history row for provider {source_provider_id}."
                            )

                        cur.execute(
                            """
                            INSERT INTO reporting.provider_department_history
                            (
                                provider_sk,
                                department_sk,
                                source_department_id,
                                effective_from,
                                observed_at,
                                evidence_basis
                            )
                            VALUES (%s, %s, %s, %s, %s, %s)
                            """,
                            (
                                provider_sk,
                                department_sk,
                                source_department_id,
                                observation_date,
                                observed_at,
                                (
                                    "Department assignment or mapping "
                                    "correction first observed by the "
                                    "prospective history synchronisation; "
                                    "actual transfer date between observations "
                                    "is unknown."
                                ),
                            ),
                        )

                        changed += 1

                    else:
                        unchanged += 1

                # Keep the provider dimension's current department aligned.
                cur.execute(
                    """
                    UPDATE reporting.dim_provider
                    SET current_department_sk = %s
                    WHERE provider_sk = %s
                      AND current_department_sk IS DISTINCT FROM %s
                    """,
                    (
                        department_sk,
                        provider_sk,
                        department_sk,
                    ),
                )

                provider_updates += cur.rowcount

            # -------------------------------------------------
            # 3. Validate the resulting current history state.
            # -------------------------------------------------

            cur.execute(
                """
                SELECT COUNT(*)
                FROM reporting.provider_department_history
                WHERE effective_to IS NULL
                """
            )

            open_rows = cur.fetchone()[0]

            if open_rows != len(source_assignments):
                raise RuntimeError(
                    "Current history row count does not match "
                    f"source provider count: {open_rows} vs "
                    f"{len(source_assignments)}."
                )

            # Every source provider must have one current history row.
            cur.execute(
                """
                SELECT COUNT(*)
                FROM reporting.dim_provider p
                LEFT JOIN reporting.provider_department_history h
                    ON h.provider_sk = p.provider_sk
                   AND h.effective_to IS NULL
                WHERE p.source_provider_id IS NOT NULL
                  AND h.provider_sk IS NULL
                """
            )

            providers_without_history = cur.fetchone()[0]

            if providers_without_history != 0:
                raise RuntimeError(
                    f"{providers_without_history} reporting providers "
                    "have no open department history row."
                )

            # Ensure no provider has multiple open history rows.
            cur.execute(
                """
                SELECT COUNT(*)
                FROM (
                    SELECT provider_sk
                    FROM reporting.provider_department_history
                    WHERE effective_to IS NULL
                    GROUP BY provider_sk
                    HAVING COUNT(*) > 1
                ) duplicates
                """
            )

            duplicate_open_rows = cur.fetchone()[0]

            if duplicate_open_rows != 0:
                raise RuntimeError(
                    f"{duplicate_open_rows} providers have multiple "
                    "open department history rows."
                )

            # Verify source, provider dimension and open history agree.
            cur.execute(
                """
                SELECT
                    p.source_provider_id,
                    p.current_department_sk,
                    h.department_sk,
                    h.source_department_id
                FROM reporting.dim_provider p
                JOIN reporting.provider_department_history h
                    ON h.provider_sk = p.provider_sk
                   AND h.effective_to IS NULL
                WHERE p.source_provider_id IS NOT NULL
                """
            )

            target_state = {
                provider_id: (
                    current_department_sk,
                    history_department_sk,
                    history_source_department_id,
                )
                for (
                    provider_id,
                    current_department_sk,
                    history_department_sk,
                    history_source_department_id,
                ) in cur.fetchall()
            }

            inconsistencies = []

            for source_provider_id, source_department_id in source_assignments:
                expected_department_sk = department_map.get(
                    source_department_id,
                    unknown_department,
                )

                expected = (
                    expected_department_sk,
                    expected_department_sk,
                    source_department_id,
                )

                actual = target_state.get(source_provider_id)

                if actual != expected:
                    inconsistencies.append(source_provider_id)

            if inconsistencies:
                raise RuntimeError(
                    "Provider department consistency validation failed "
                    f"for {len(inconsistencies)} providers. "
                    f"Sample source provider IDs: {inconsistencies[:10]}"
                )

            print(f"Target database: {target_db}")
            print(
                f"Source providers observed: {len(source_assignments)}"
            )
            print(f"New history rows: {inserted}")
            print(f"Department changes captured: {changed}")
            print(f"Unchanged assignments: {unchanged}")
            print(f"Provider dimension updates: {provider_updates}")
            print(f"Open history rows after sync: {open_rows}")
            print(
                "Providers without open history: "
                f"{providers_without_history}"
            )
            print(
                f"Providers with duplicate open rows: {duplicate_open_rows}"
            )
            print("Provider department consistency check: passed")

    # Reaching this point means the target transaction committed.
    print("Provider department history synchronisation committed.")


if __name__ == "__main__":
    main()

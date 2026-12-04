from pathlib import Path
import psycopg
from psycopg import sql

ROOT = Path("/workspace")

def read_env():
    values = {}
    for line in (ROOT / ".env").read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            key, value = line.split("=", 1)
            values[key.strip()] = value.strip().strip('"').strip("'")
    return values

def ensure_role(cur, username, password):
    cur.execute("SELECT 1 FROM pg_roles WHERE rolname = %s", (username,))
    if cur.fetchone():
        statement = sql.SQL(
            "ALTER ROLE {} WITH LOGIN PASSWORD {} CONNECTION LIMIT 5 "
            "NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS"
        ).format(sql.Identifier(username), sql.Literal(password))
    else:
        statement = sql.SQL(
            "CREATE ROLE {} WITH LOGIN PASSWORD {} CONNECTION LIMIT 5 "
            "NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS"
        ).format(sql.Identifier(username), sql.Literal(password))
    cur.execute(statement)

def main():
    config = read_env()
    admin = {
        "host": "healthtech-de04-scale3-postgres",
        "port": 5432,
        "user": config["POSTGRES_USER"],
        "password": config["POSTGRES_PASSWORD"],
    }

    with psycopg.connect(dbname="clinical_source", **admin) as conn:
        with conn.cursor() as cur:
            ensure_role(cur, "de04_source_reader", config["ETL_SOURCE_PASSWORD"])
            ensure_role(cur, "de04_reporting_writer", config["ETL_REPORTING_PASSWORD"])
            cur.execute("GRANT CONNECT ON DATABASE clinical_source TO de04_source_reader")
            cur.execute("GRANT USAGE ON SCHEMA clinical TO de04_source_reader")
            cur.execute("GRANT SELECT ON ALL TABLES IN SCHEMA clinical TO de04_source_reader")
            cur.execute("ALTER ROLE de04_source_reader SET default_transaction_read_only = on")
            cur.execute("GRANT CONNECT ON DATABASE healthtech_reporting TO de04_reporting_writer")

    with psycopg.connect(dbname="healthtech_reporting", **admin) as conn:
        with conn.cursor() as cur:
            cur.execute("GRANT USAGE ON SCHEMA reporting TO de04_reporting_writer")
            cur.execute(
                "GRANT SELECT, INSERT, UPDATE, DELETE "
                "ON ALL TABLES IN SCHEMA reporting TO de04_reporting_writer"
            )
            cur.execute(
                "GRANT USAGE, SELECT, UPDATE "
                "ON ALL SEQUENCES IN SCHEMA reporting TO de04_reporting_writer"
            )

    print("Scale-test ETL roles and permissions configured successfully.")
    print("Source role: de04_source_reader (default read-only)")
    print("Target role: de04_reporting_writer (reporting schema permissions)")

if __name__ == "__main__":
    main()
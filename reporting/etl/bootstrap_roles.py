import os
import secrets
from pathlib import Path

import psycopg
from psycopg import sql

ROOT = Path("/workspace")
ENV_FILE = ROOT / ".env"
SOURCE_ROLE = "de04_source_reader"
REPORTING_ROLE = "de04_reporting_writer"

def read_env(path):
    values = {}
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            key, value = line.split("=", 1)
            values[key.strip()] = value.strip().strip("\"").strip("\'")
    return values

def write_env(path, updates):
    lines = path.read_text(encoding="utf-8-sig").splitlines()
    found = set()
    output = []
    for line in lines:
        key = line.split("=", 1)[0].strip() if "=" in line else ""
        if key in updates:
            output.append(f"{key}={updates[key]}")
            found.add(key)
        else:
            output.append(line)
    for key, value in updates.items():
        if key not in found:
            output.append(f"{key}={value}")
    temporary = path.with_suffix(".env.tmp")
    temporary.write_text("\n".join(output) + "\n", encoding="utf-8")
    os.chmod(temporary, 0o600)
    temporary.replace(path)

def ensure_role(cur, username, password):
    cur.execute("SELECT 1 FROM pg_roles WHERE rolname = %s", (username,))
    exists = cur.fetchone() is not None
    if exists:
        statement = sql.SQL(
            "ALTER ROLE {} LOGIN PASSWORD {} CONNECTION LIMIT 5 "
            "NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS"
        ).format(sql.Identifier(username), sql.Literal(password))
    else:
        statement = sql.SQL(
            "CREATE ROLE {} LOGIN PASSWORD {} CONNECTION LIMIT 5 "
            "NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS"
        ).format(sql.Identifier(username), sql.Literal(password))
    cur.execute(statement)

def main():
    if not ENV_FILE.is_file():
        raise RuntimeError(".env file not found")
    config = read_env(ENV_FILE)
    if not config.get("POSTGRES_USER") or not config.get("POSTGRES_PASSWORD"):
        raise RuntimeError("Required administrator settings are missing")

    credentials = {
        "ETL_SOURCE_USER": SOURCE_ROLE,
        "ETL_SOURCE_PASSWORD": secrets.token_urlsafe(32),
        "ETL_REPORTING_USER": REPORTING_ROLE,
        "ETL_REPORTING_PASSWORD": secrets.token_urlsafe(32),
    }
    write_env(ENV_FILE, credentials)

    admin = {
        "host": "db",
        "port": 5432,
        "user": config["POSTGRES_USER"],
        "password": config["POSTGRES_PASSWORD"],
    }

    with psycopg.connect(dbname="clinical_source", **admin) as conn:
        with conn.cursor() as cur:
            ensure_role(cur, SOURCE_ROLE, credentials["ETL_SOURCE_PASSWORD"])
            ensure_role(cur, REPORTING_ROLE, credentials["ETL_REPORTING_PASSWORD"])
            cur.execute("GRANT CONNECT ON DATABASE clinical_source TO de04_source_reader")
            cur.execute("GRANT USAGE ON SCHEMA clinical TO de04_source_reader")
            cur.execute("GRANT SELECT ON ALL TABLES IN SCHEMA clinical TO de04_source_reader")
            cur.execute("ALTER ROLE de04_source_reader SET default_transaction_read_only = on")
            cur.execute("GRANT CONNECT ON DATABASE healthtech_reporting TO de04_reporting_writer")

    with psycopg.connect(dbname="healthtech_reporting", **admin) as conn:
        with conn.cursor() as cur:
            cur.execute("GRANT USAGE ON SCHEMA reporting TO de04_reporting_writer")
            cur.execute("GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA reporting TO de04_reporting_writer")
            cur.execute("GRANT USAGE, SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA reporting TO de04_reporting_writer")

    print("ETL roles and database permissions configured successfully.")
    print("Credentials saved to .env. Password values were not displayed.")

if __name__ == "__main__":
    main()

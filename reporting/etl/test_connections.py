from pathlib import Path
import psycopg

ROOT = Path("/workspace")

def read_env():
    values = {}
    for line in (ROOT / ".env").read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            key, value = line.split("=", 1)
            values[key.strip()] = value.strip().strip("\"").strip("\'")
    return values

def main():
    config = read_env()

    source = {
        "host": "db", "port": 5432, "dbname": "clinical_source",
        "user": config["ETL_SOURCE_USER"],
        "password": config["ETL_SOURCE_PASSWORD"],
    }
    reporting = {
        "host": "db", "port": 5432, "dbname": "healthtech_reporting",
        "user": config["ETL_REPORTING_USER"],
        "password": config["ETL_REPORTING_PASSWORD"],
    }

    print("===== SOURCE READER CONNECTION =====")
    with psycopg.connect(**source) as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT current_database(), current_user, current_setting('transaction_read_only')")
            database, username, read_only = cur.fetchone()
            cur.execute("SELECT COUNT(*) FROM clinical.encounters")
            encounter_count = cur.fetchone()[0]
            print(f"Database: {database}")
            print(f"Role: {username}")
            print(f"Transaction read-only: {read_only}")
            print(f"Source encounters readable: {encounter_count}")
            if read_only != "on":
                raise RuntimeError("Source connection is not read-only")

    print("\n===== REPORTING WRITER CONNECTION =====")
    with psycopg.connect(**reporting) as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT current_database(), current_user")
            database, username = cur.fetchone()
            cur.execute("SELECT COUNT(*) FROM reporting.fact_encounter")
            fact_count = cur.fetchone()[0]
            print(f"Database: {database}")
            print(f"Role: {username}")
            print(f"Reporting fact table accessible; current rows: {fact_count}")

    print("\nBoth restricted ETL connections passed.")

if __name__ == "__main__":
    main()

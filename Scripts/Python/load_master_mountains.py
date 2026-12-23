import psycopg2
import os
from dotenv import load_dotenv

# ============================================================
# This script loads the bronze.mountains_stg PostgreSQL table
# into the master_mountains.csv file as a backup and can be used for 
# loading into the staged table when starting the project from scratch.
#
# bronze.mountains_stg is the source of truth table.
#
# This script is a part of 'mountain_conditions_dag.py'. It is ran
# before the SQL script 'load_mountains_silver.sql'. NEEDS TO BE REMOVED!!!!!
# ============================================================

CSV_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'master_mountains.csv')

COUNT_QUERY = "SELECT COUNT(*) FROM bronze.mountains_stg"

EXPORT_QUERY = """
    COPY (
        SELECT
            mountain_id,
            mountain_name,
            mountain_range,
            elevation_ft,
            elevation_m,
            prominence_ft,
            prominence_m,
            isolation_mi,
            isolation_km,
            mountain_latitude,
            mountain_longitude,
            mountain_timezone
        FROM bronze.mountains_stg
        ORDER BY mountain_id
    ) TO STDOUT WITH (FORMAT CSV, HEADER true)
"""

# -----------
# Load
# -----------
def export_mountains(csv_path=CSV_PATH):
    print("=" * 50)
    print(">> Loading mountain data into master_mountains.csv...")
    print("=" * 50)

    conn = psycopg2.connect(
        dbname=os.getenv('DB_NAME'),
        user=os.getenv('DB_USERNAME'),
        password=os.getenv('DB_PASSWORD'),
        host=os.getenv('DB_HOST'),
        port=os.getenv('DB_PORT')
    )
    tmp_path = f"{csv_path}.tmp"

    try:
        with conn.cursor() as cur:
            print("=" * 50)
            print(">> Reading bronze.mountains_stg...")
            print("=" * 50)

            # Don't replace a good backup with an empty one
            cur.execute(COUNT_QUERY)
            row_count = cur.fetchone()[0]
            if row_count == 0:
                raise ValueError("bronze.mountains_stg is empty. CSV not overwritten.")
            print(f"Found {row_count} rows in bronze.mountains_stg.")

            # Write to a temp file first, so a failure leaves the old CSV intact
            with open(tmp_path, 'w', newline='', encoding='utf-8') as f:
                cur.copy_expert(EXPORT_QUERY, f)

        os.replace(tmp_path, csv_path)
        print(f"Hallelujah! {row_count} rows written to {csv_path}.")

    except Exception as e:
        print(f"Error loading data: {e}")
        raise
    finally:
        conn.close()

def main():
    load_dotenv()
    export_mountains()

    print("=" * 50)
    print(">> Done.")
    print("=" * 50)

if __name__ == "__main__":
    main()
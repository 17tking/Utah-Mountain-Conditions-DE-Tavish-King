import requests
import psycopg2
from psycopg2.extras import execute_values
import json
import time
from datetime import timezone, datetime
import os
from dotenv import load_dotenv
from utils import get_summits

# ===============================================================
# This script extracts daily weather alerts for all summits listed
# in the mountains_stg table using the OpenWeather One Call 3.0 API.
#
# It stores the raw alert data in the bronze.alerts_stg PostgreSQL table
# as JSONB, ensuring no duplicates via a unique index on (mountain_id,
# event, start, end). 
# 
# The script also handles incremental loading (1x daily) and
# timestamps each pull for tracking purposes.
#
# NEW: create_date removed because SQL DDL stores it as current_timestamp.
# Meaning, its not required to be in here and will populate when loaded.
# ===============================================================

load_dotenv()

OWKEY = os.getenv('OWKEY')

# ------------
# API Caller
# ------------
def fetch_alerts(latitude, longitude):
    ow_url = (
        f"https://api.openweathermap.org/data/3.0/onecall?"
        f"lat={latitude}&lon={longitude}&exclude=current,minutely,hourly,daily&appid={OWKEY}"
    )

    try:
        r = requests.get(ow_url, timeout=10)
        r.raise_for_status()
        alert_data = r.json()
    except Exception as e:
        print(f"API error for ({latitude}, {longitude}): {e}")
        return []
    
    alerts = alert_data.get("alerts") or []

    return alerts


# -----------------------------
# Loops through all 50 summits
# -----------------------------
def extract_all_summits():
    results = []
    failed_summits = []
    summits = get_summits()

    for s in summits:
        alerts = fetch_alerts(s["mountain_latitude"], s["mountain_longitude"])

        # fetch_alerts returns [] on error, so track which summits came back empty
        # due to API failure vs. genuinely having no alerts
        if alerts is None:
            failed_summits.append(s["mountain_id"])
            continue

        # Record ingestion time in UTC
        create_date = datetime.now(timezone.utc).isoformat()

        # Record load date
        load_date = datetime.now(timezone.utc).strftime("%Y-%m-%d")

        for a in alerts:
            results.append({
                "mountain_id": s["mountain_id"],
                "load_date": load_date,
                "alert_json": a,
                "create_date": create_date
            })

        time.sleep(0.5)
    
    if failed_summits:
        raise RuntimeError(f"API calls failed for {len(failed_summits)} summit(s): {failed_summits}")

    return results


# -----------------------------------------
# Loading raw json alert data to postgreSQL
# -----------------------------------------
def load_alerts_to_postgres(results):
    if not results:
        print("No alerts to load.")
        return
    
    conn = psycopg2.connect(
        dbname=os.getenv('DB_NAME'),
        user=os.getenv('DB_USERNAME'),
        password=os.getenv('DB_PASSWORD'),
        host=os.getenv('DB_HOST'),
        port=os.getenv('DB_PORT')
    )
    cur = conn.cursor()

    insert_alerts_query = """
        INSERT INTO bronze.alerts_stg (
            mountain_id,
            load_date,
            alert_json,
            create_date
            ) VALUES %s
        ON CONFLICT (mountain_id,load_date,(alert_json->>'sender_name'),(alert_json->>'event'),(alert_json->>'start'),(alert_json->>'end')
) DO UPDATE SET
    alert_json  = excluded.alert_json,
    create_date = excluded.create_date
    """

    # Preparing data for execute values
    values = [
        (
            r["mountain_id"],
            r["load_date"],
            json.dumps(r["alert_json"]),
            r["create_date"]
        )
        for r in results
    ]

    try:
        execute_values(cur, insert_alerts_query, values)
        conn.commit()
        print(f"Sick! {cur.rowcount} new alerts inserted into bronze.alerts_stg")
    except Exception as e:
        conn.rollback()
        print(f"Error inserting alerts: {e}")
        raise
    finally:
        cur.close()
        conn.close()


# -------
# Main
# -------
def main():
    start_time = time.time()
    print("=" * 50)
    print(f">> Extracting Alert data from OpenWeather...")
    print("=" * 50)
    results = extract_all_summits()
    print("=" * 50)
    print(f">> Fetched {len(results)} alerts.")
    print("=" * 50)
    load_alerts_to_postgres(results)
    print("=" * 50)
    end_time = time.time()
    print(f">> Load Duration: {round(end_time - start_time, 2)} secs")
 
 
if __name__ == "__main__":
    main()

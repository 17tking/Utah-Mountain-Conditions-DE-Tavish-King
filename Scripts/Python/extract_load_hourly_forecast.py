import psycopg2
from psycopg2.extras import execute_values
from datetime import timezone, datetime
from dotenv import load_dotenv
import os
import json
import time
import copy
from utils import get_summits, log_api_call, call_api_with_retry, generate_tablerow_id  # custom function to retrieve summits list
 
# ===============================================================================================
# This script extracts on-the-hour weather forecasts for all summits listed from the Open-Meteo API.
# It stores the raw JSON response along with basic metadata (elevation, create_date)
# in the `bronze.hourly_stg` PostgreSQL table.
#
# This script is intended to run 1x/day.
# =================================================================================================
 
 
def main():
    start_time = time.time()
 
    load_dotenv()
 
    # -----------------------
    # Open-Meteo API Setup
    # -----------------------
    meteo_url = "https://api.open-meteo.com/v1/forecast"
 
    # Base parameters for hourly forecast. Latitude and longitude will be set per summit.
    base_params = {
        "latitude": None,
        "longitude": None,
        "hourly": [
            "temperature_2m", "relative_humidity_2m", "dew_point_2m", "apparent_temperature",
            "precipitation_probability", "precipitation", "rain", "showers", "snowfall",
            "snow_depth", "weather_code", "surface_pressure", "cloud_cover", "visibility",
            "wind_speed_10m", "wind_speed_80m", "wind_direction_10m", "wind_direction_80m",
            "wind_gusts_10m", "uv_index", "is_day", "sunshine_duration", "freezing_level_height"
        ],
        "models": "best_match",
        "timezone": "auto",
        "forecast_days": 1
    }
 
    # ------------------
    # Retrieve Summits
    # ------------------
    summits = get_summits()
    rows = []
    failed_summits = []
 
    # ------------------------------
    # API Loop and Data Extraction
    # ------------------------------
    print("=" * 50)
    print(f">> Extracting Hourly Forecast data from OpenMeteo...")
    print("=" * 50)
 
    for s in summits:
        # Lat and Long derive from summit list
        params = copy.deepcopy(base_params)
        params["latitude"] = s["mountain_latitude"]
        params["longitude"] = s["mountain_longitude"]
 
        # Make request to Open-Meteo API
        start = time.time()
        r = call_api_with_retry(meteo_url, params)
        elapsed_ms = round((time.time() - start) * 1000)
        time.sleep(5)
 
        log_api_call(
            source='openmeteo',
            endpoint=meteo_url,
            mountain_id=s['mountain_id'],
            status_code=r.status_code,
            response_time=elapsed_ms,
            success=r.status_code == 200
        )

        if r is None or r.status_code != 200:
            print(f"Failed for summit mountain_id={s['mountain_id']} — status {r.status_code}")
            print(f"Response: {r.text}")
            failed_summits.append(s["mountain_id"])
            continue
 
        # Parse JSON response
        hourly_json = r.json()
        create_date = datetime.now(timezone.utc).isoformat()
        measured_at = hourly_json.get("elevation")

        # generating hourly row IDs inside JSON for ingestion into silver layer
        hourly = hourly_json.get("hourly", {})
        hourly["hourly_id"] = [generate_tablerow_id() for _ in hourly.get("time", [])]

        rows.append((
                s["mountain_id"],
                measured_at,
                json.dumps(hourly_json),
                create_date
            ))
 
    # ------------------------------------
    # Insert into PostgreSQL Bronze Table
    # ------------------------------------
    insert_hourly_query = """
        INSERT INTO bronze.hourly_stg (
            mountain_id,
            measured_at,
            hourly_json,
            create_date
        ) VALUES %s
        ON CONFLICT (mountain_id) DO UPDATE SET
            measured_at = excluded.measured_at,
            hourly_json = excluded.hourly_json,
            create_date = excluded.create_date
    """
 
    conn = psycopg2.connect(
        dbname=os.getenv('DB_NAME'),
        user=os.getenv('DB_USERNAME'),
        password=os.getenv('DB_PASSWORD'),
        host=os.getenv('DB_HOST'),
        port=os.getenv('DB_PORT')
    )
    cur = conn.cursor()
 
    try:
        execute_values(cur, insert_hourly_query, rows)
        conn.commit()
        print(f"Kobe! {cur.rowcount} rows inserted into bronze.hourly_stg")
    except Exception as e:
        conn.rollback()
        print("=" * 50)
        print("ERROR OCCURRED DURING HOURLY FORECAST INSERT")
        print(f"Error Message: {str(e)}")
        print(f"Error Type: {type(e).__name__}")
        print("=" * 50)
        raise
    finally:
        cur.close()
        conn.close()
 
    # Raise after DB work is done so partial failures don't get swallowed
    if failed_summits:
        raise RuntimeError(f"API calls failed for {len(failed_summits)} summit(s): {failed_summits}")
 
    end_time = time.time()
    print("-" * 50)
    print(f">> Load Duration: {round(end_time - start_time, 2)} secs")
    print("-" * 50)
 
 
if __name__ == "__main__":
    main()
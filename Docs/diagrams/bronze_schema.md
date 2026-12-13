# Bronze Layer Schema Documentation

## Overview

The Bronze layer stores raw, unmodified data as ingested from external APIs. Tables are append-only and serve as the source of truth for all downstream Silver transformations. No cleaning, normalization, or business logic is applied at this layer.

**Design principles:**
- Raw JSON responses are stored in JSONB columns for flexibility
- Unique indexes prevent duplicate ingestion runs
- All tables retain `latitude`, `longitude`, and location metadata at the row level (denormalized by design)
- `mountains_stg` and `weathercodes` must be populated before loading any forecast tables

> **Warning:** Re-running the DDL script will drop and recreate all tables. Ensure backups are in place before running.

---

## Tables

### `bronze.mountains_stg`
Raw mountain summit reference data scraped from Wikipedia. Serves as the base dimension table for all bronze fact tables.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `mountain_id` | INT | PRIMARY KEY | Unique mountain identifier |
| `mountain_name` | VARCHAR(100) | | Mountain name |
| `mountain_range` | VARCHAR(100) | | Mountain range name |
| `elevation_ft` | INT | | Summit elevation in feet |
| `elevation_m` | INT | | Summit elevation in meters |
| `prominence_ft` | INT | | Topographic prominence in feet |
| `prominence_m` | INT | | Topographic prominence in meters |
| `isolation_mi` | DECIMAL(6,2) | | Isolation in miles |
| `isolation_km` | DECIMAL(6,2) | | Isolation in kilometers |
| `mountain_latitude` | DECIMAL(9,6) | | Summit latitude |
| `mountain_longitude` | DECIMAL(9,6) | | Summit longitude |
| `mountain_timezone` | VARCHAR(50) | | Local timezone string |
| `create_date` | TIMESTAMP | DEFAULT CURRENT_TIMESTAMP | Row insertion timestamp |

---

### `bronze.alerts_stg`
Raw weather alert data per mountain from the OpenWeather API. Each row stores a full alert JSON payload.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `mountain_id` | INT | FK → wiki_mtns | Mountain identifier |
| `alert_latitude` | FLOAT | NOT NULL | Request latitude |
| `alert_longitude` | FLOAT | NOT NULL | Request longitude |
| `create_date` | TIMESTAMP | NOT NULL | Ingestion timestamp (MT) |
| `alert_json` | JSONB | NOT NULL | Raw alert payload from API |
| `alert_id` | VARCHAR | PRIMARY KEY | row ID |


---

### `bronze.daily_stg`
Raw daily forecast JSON responses per mountain from the Open-Meteo API. One row per mountain per pipeline run.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `mountain_id` | INT | FK → wiki_mtns | Mountain identifier |
| `daily_latitude` | FLOAT | NOT NULL | Request latitude |
| `daily_longitude` | FLOAT | NOT NULL | Request longitude |
| `measured_at` | INT | | API-returned elevation in meters |
| `create_date` | TIMESTAMP | NOT NULL | Ingestion timestamp (MT) |
| `daily_json` | JSONB | NOT NULL | Raw daily forecast payload from API |

---

### `bronze.hourly_stg`
Raw hourly forecast JSON responses per mountain from the Open-Meteo API. One row per mountain per pipeline run.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `mountain_id` | INT | FK → wiki_mtns | Mountain identifier |
| `mountain_latitude` | FLOAT | NOT NULL | Request latitude |
| `mountain_longitude` | FLOAT | NOT NULL | Request longitude |
| `measured_at` | INT | | API-returned elevation in meters |
| `create_date` | TIMESTAMP | NOT NULL | Ingestion timestamp (MT) |
| `hourly_json` | JSONB | NOT NULL | Raw hourly forecast payload from API |

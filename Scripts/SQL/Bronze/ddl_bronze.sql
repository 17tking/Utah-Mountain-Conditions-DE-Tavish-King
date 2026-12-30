/*
=============================================================
DDL Script: Create Bronze Tables
=============================================================
Script Purpose:
	This script creates all raw tables in the 'bronze' schema,
	dropping existing tables if they already exist.

	Run this script to re-define the DDL structure of 'bronze'
	tables.

Note: 
	After running this script, you will need to run the
	python scripts that populate the data.
	Ensure that `mountains_stg` and `weathercodes` are populated first before loading!!

Warning: 
	Running this script will erase data and tables. Ensure
	there are backups in place.
=============================================================
*/


-- -------------------------
-- bronze.mountains_stg
-- -------------------------
-- DROP TABLE IF EXISTS bronze.mountains_stg cascade;

CREATE TABLE bronze.mountains_stg (
    mountain_id         INT            PRIMARY KEY,
    mountain_name       VARCHAR(100),
    mountain_range      VARCHAR(100),
    elevation_ft        INT,
    elevation_m         INT,
    prominence_ft       INT,
    prominence_m        INT,
    isolation_mi        DECIMAL(6,2),
    isolation_km        DECIMAL(6,2),
    mountain_latitude   DECIMAL(9,6),
    mountain_longitude  DECIMAL(9,6),
	mountain_timezone   VARCHAR(50),
    create_date         TIMESTAMPTZ    NOT NULL DEFAULT(CURRENT_TIMESTAMP)
);


-- -------------------------
-- bronze.alerts_stg
-- -------------------------
DROP TABLE IF EXISTS bronze.alerts_stg cascade;

CREATE TABLE bronze.alerts_stg (
    mountain_id      INT           REFERENCES bronze.mountains_stg(mountain_id),
    load_date        DATE,
    alert_json       JSONB         NOT NULL,
    create_date      TIMESTAMPTZ   NOT NULL DEFAULT(CURRENT_TIMESTAMP)
);

-- Unique index to prevent duplicate alerts
CREATE UNIQUE INDEX bronze_alerts_unique_idx
ON bronze.alerts_stg (
    mountain_id,
    load_date,
    (alert_json->>'sender_name'),
    (alert_json->>'event'),
    (alert_json->>'start'),
    (alert_json->>'end')
);


-- -------------------------
-- bronze.daily_stg
-- -------------------------
DROP TABLE IF EXISTS bronze.daily_stg cascade;

CREATE TABLE bronze.daily_stg (
    mountain_id             INT             PRIMARY KEY REFERENCES bronze.mountains_stg(mountain_id),
    measured_at             INT,
    load_date               DATE,           -- for append purposes
    daily_json              JSONB           NOT NULL,
    create_date             TIMESTAMPTZ     NOT NULL DEFAULT(CURRENT_TIMESTAMP)
);

-- Unique index to prevent duplicate ingestion runs
CREATE UNIQUE INDEX if NOT EXISTS bronze_openmeteo_daily_unique_index
ON bronze.daily_stg (mountain_id, load_date);


-- -------------------------
-- bronze.hourly_stg
-- -------------------------
DROP TABLE IF EXISTS bronze.hourly_stg cascade;

CREATE TABLE bronze.hourly_stg (
    mountain_id             INT             PRIMARY KEY REFERENCES bronze.mountains_stg(mountain_id),
    measured_at             INT,
    load_date               DATE,           -- for append purposes
    hourly_json             JSONB           NOT NULL,
    create_date             TIMESTAMPTZ     NOT NULL DEFAULT(CURRENT_TIMESTAMP) -- timestamp will be created if none is ingested from extract_load script
);

-- Unique index to prevent duplicate ingestion runs
CREATE UNIQUE INDEX if NOT EXISTS bronze_openmeteo_hourly_unique_index
ON bronze.hourly_stg (mountain_id, load_date);
/*
=============================================================
DDL Script: Create Silver Tables
=============================================================
Script Purpose:
	The Silver layer stores cleaned, normalized, and validated 
	data extracted from the Bronze raw tables. All tables are 
	designed in 3rd Normal Form (3NF) to eliminate redundancy 
	and ensure data integrity.

Notes:
	- Each table includes constraints to enforce data quality
	- Tables are designed for incremental loading with upserts
	- JSON fields from Bronze are transformed into relational columns
	- No business logic or aggregation is applied
	- mountain_latitude, mountain_longitude, elevation, and mountain_timezone are mountain-level
	  attributes and live only in silver.mountains — they are not
	  repeated in fact tables (3NF)
=============================================================
*/


-- -------------------------
-- silver.mountains
-- -------------------------
drop table if exists silver.mountains cascade;

create table silver.mountains (
    mountain_id          INT             PRIMARY KEY,
    mountain_name        VARCHAR(100),
    mountain_range       VARCHAR(100),
    elevation_ft         INT             CHECK (elevation_ft > 0),
    elevation_m          INT             CHECK (elevation_m > 0),
    prominence_ft        INT,
    prominence_m         INT,
    isolation_mi         DECIMAL(6,2),
    isolation_km         DECIMAL(6,2),
    mountain_latitude    DECIMAL(9,6)    NOT NULL CHECK (mountain_latitude BETWEEN -90 AND 90),
    mountain_longitude   DECIMAL(9,6)    NOT NULL CHECK (mountain_longitude BETWEEN -180 AND 180),
    mountain_timezone    VARCHAR(50),
    create_date          TIMESTAMPTZ     NOT NULL DEFAULT CURRENT_TIMESTAMP
);


-- -------------------------
-- silver.weathercodes
-- -------------------------
-- drop table if exists silver.weathercodes cascade;

create table silver.weathercodes (
    weather_code    INT         NOT NULL,
    description     TEXT        NOT NULL,
    image_url       TEXT        NOT NULL,
    PRIMARY KEY (weather_code)
);


-- ----------------------------
-- silver.alerts
-- ----------------------------
drop table if exists silver.alerts cascade;

create table silver.alerts (
    mountain_id      INT             NOT NULL REFERENCES silver.mountains(mountain_id),
    sender_name      VARCHAR(100),
    event_name       VARCHAR(100)    NOT NULL,
    start_time       TIMESTAMPTZ     NOT NULL,
    end_time         TIMESTAMPTZ     NOT NULL CHECK (end_time >= start_time),
    description      TEXT,
    alert_tags       JSONB,
    create_date      TIMESTAMPTZ     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

create unique index if not exists silver_alerts_unique_idx
on silver.alerts (mountain_id, sender_name, event_name, start_time);


-- ----------------------------
-- silver.daily
-- ----------------------------
drop table if exists silver.daily cascade;

create table silver.daily (
    mountain_id                         INT             NOT NULL REFERENCES silver.mountains(mountain_id),
    forecast_date                       DATE            NOT NULL,
    measured_at                         INT,
    sunrise                             TIMESTAMP,
    sunset                              TIMESTAMP,
    weather_code                        INT             REFERENCES silver.weathercodes(weather_code),
    uv_index_max                        NUMERIC(5,2),
    sunshine_duration_seconds           NUMERIC(10,2)   CHECK (sunshine_duration_seconds >= 0),
    daylight_duration_seconds           NUMERIC(10,2)   CHECK (daylight_duration_seconds >= 0),
    visibility_max_m                    NUMERIC(10,2),
    visibility_min_m                    NUMERIC(10,2),
    visibility_mean_m                   NUMERIC(10,2),
    cloud_cover_max_pct                 INT             CHECK (cloud_cover_max_pct BETWEEN 0 AND 100),
    cloud_cover_min_pct                 INT             CHECK (cloud_cover_min_pct BETWEEN 0 AND 100),
    cloud_cover_mean_pct                INT             CHECK (cloud_cover_mean_pct BETWEEN 0 AND 100),
    rain_sum_mm                         NUMERIC(10,2)   CHECK (rain_sum_mm >= 0),
    showers_sum_mm                      NUMERIC(10,2)   CHECK (showers_sum_mm >= 0),
    snowfall_sum_cm                     NUMERIC(10,2)   CHECK (snowfall_sum_cm >= 0),
    precipitation_sum_mm                NUMERIC(10,2)   CHECK (precipitation_sum_mm >= 0),
    precipitation_hours                 NUMERIC(10,2)   CHECK (precipitation_hours >= 0),
    precipitation_probability_max_pct   INT             CHECK (precipitation_probability_max_pct BETWEEN 0 AND 100),
    precipitation_probability_min_pct   INT             CHECK (precipitation_probability_min_pct BETWEEN 0 AND 100),
    precipitation_probability_mean_pct  INT             CHECK (precipitation_probability_mean_pct BETWEEN 0 AND 100),
    dew_point_2m_max_celsius            NUMERIC(5,2),
    dew_point_2m_min_celsius            NUMERIC(5,2),
    dew_point_2m_mean_celsius           NUMERIC(5,2),
    temperature_2m_max_celsius          NUMERIC(5,2),
    temperature_2m_min_celsius          NUMERIC(5,2),
    temperature_2m_mean_celsius         NUMERIC(5,2),
    apparent_temperature_max_celsius    NUMERIC(5,2),
    apparent_temperature_min_celsius    NUMERIC(5,2),
    apparent_temperature_mean_celsius   NUMERIC(5,2),
    wind_gusts_10m_max_kmh              NUMERIC(10,2),
    wind_gusts_10m_min_kmh              NUMERIC(10,2),
    wind_gusts_10m_mean_kmh             NUMERIC(10,2),
    wind_speed_10m_max_kmh              NUMERIC(10,2),
    wind_speed_10m_min_kmh              NUMERIC(10,2),
    wind_speed_10m_mean_kmh             NUMERIC(10,2),
    wind_direction_10m_dominant         INT,
    surface_pressure_max_hpa            NUMERIC(10,2),
    surface_pressure_min_hpa            NUMERIC(10,2),
    surface_pressure_mean_hpa           NUMERIC(10,2),
    relative_humidity_2m_max_pct        INT             CHECK (relative_humidity_2m_max_pct BETWEEN 0 AND 100),
    relative_humidity_2m_min_pct        INT             CHECK (relative_humidity_2m_min_pct BETWEEN 0 AND 100),
    relative_humidity_2m_mean_pct       INT             CHECK (relative_humidity_2m_mean_pct BETWEEN 0 AND 100),
    create_date                         TIMESTAMPTZ     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE silver.daily
    ADD CONSTRAINT uq_mountain_forecast UNIQUE (mountain_id, forecast_date);


-- ----------------------------
-- silver.hourly
-- ----------------------------
drop table if exists silver.hourly cascade;

create table silver.hourly (
    mountain_id                        INT             NOT NULL REFERENCES silver.mountains(mountain_id),
    forecast_date                      DATE            NOT NULL,
    forecast_hour                      TIME            NOT NULL,
    measured_at                        INT,
    weather_code                       INT             REFERENCES silver.weathercodes(weather_code),
    uv_index                           NUMERIC(5,2),
    is_day                             INT,
    visibility_m                       NUMERIC(10,2),
    cloud_cover_pct                    INT             CHECK (cloud_cover_pct BETWEEN 0 AND 100),
    freezing_level_height_m            NUMERIC(10,2),
    rain_mm                            NUMERIC(10,2)   CHECK (rain_mm >= 0),
    showers_mm                         NUMERIC(10,2)   CHECK (showers_mm >= 0),
    snowfall_cm                        NUMERIC(10,2)   CHECK (snowfall_cm >= 0),
    snow_depth_m                       NUMERIC(10,2)   CHECK (snow_depth_m >= 0),
    precipitation_mm                   NUMERIC(10,2)   CHECK (precipitation_mm >= 0),
    precipitation_probability_pct      INT             CHECK (precipitation_probability_pct BETWEEN 0 AND 100),
    temperature_2m_celsius             NUMERIC(5,2),
    apparent_temperature_celsius       NUMERIC(5,2),
    relative_humidity_2m_pct           INT             CHECK (relative_humidity_2m_pct BETWEEN 0 AND 100),
    dew_point_2m_celsius               NUMERIC(5,2),
    wind_gusts_10m_kmh                 NUMERIC(10,2),
    wind_speed_10m_kmh                 NUMERIC(10,2),
    wind_speed_80m_kmh                 NUMERIC(10,2),
    wind_direction_10m                 INT,
    wind_direction_80m                 INT,
    surface_pressure_hpa               NUMERIC(10,2),
    create_date                        TIMESTAMPTZ     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE silver.hourly
    ADD CONSTRAINT uq_mountain_forecast_hour
    UNIQUE (mountain_id, forecast_date, forecast_hour);

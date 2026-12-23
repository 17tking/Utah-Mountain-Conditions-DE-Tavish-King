/*
======================================================
INSERT NEW MOUNTAIN
======================================================
Script Purpose: 
	For adding a new mountain to the database.
	This is a standalone script not connected
	to a DAG or automation.

Notes: 
	- this will get loaded into bronze.mountains_stg
	- mountain ID is the next row # in the staging
	table
	- Latittude and Longitude are most accurate on 
	OpenMeteo where it will forecast at close to peak
	elevation
======================================================
ALTER TABLE bronze.mountains_stg
    ADD CONSTRAINT uq_mountain UNIQUE (mountain_name, mountain_range);
*/

-- ------------------------
-- insert statement
-- ------------------------
INSERT INTO bronze.mountains_stg (mountain_id,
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
								   mountain_timezone)
VALUES
    (
	-- mountain_id
	56,
	-- mountain_name
	'Longs Peak',
	-- mountain_range
	'Front Range',
	-- elevation_ft
	14260,
	-- elevation_m
	4346,
	-- prominence_ft
	2940,
	-- prominence_m
	896,
	-- isolation_mi
	43.6,
	-- isolation_km
	70.2,
	-- mountain_latitude
	40.2547,
	-- mountain_longitude
	-105.6158,
	-- mountain_timezone
	'America/Denver'
	 )
ON CONFLICT (mountain_name, mountain_range) DO UPDATE SET
    elevation_ft       = EXCLUDED.elevation_ft,
    elevation_m        = EXCLUDED.elevation_m,
    prominence_ft      = EXCLUDED.prominence_ft,
    prominence_m       = EXCLUDED.prominence_m,
    isolation_mi       = EXCLUDED.isolation_mi,
    isolation_km       = EXCLUDED.isolation_km,
    mountain_latitude  = EXCLUDED.mountain_latitude,
    mountain_longitude = EXCLUDED.mountain_longitude,
    mountain_timezone  = EXCLUDED.mountain_timezone;
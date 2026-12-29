/*

Script Purpose:
	Inserting bronze.hourly_stg data into silver layer with constraints for idempotency.

Notes:
	The pipeline maintains one forecast record per mountain per hour. 
	Running the insert multiple times on the same hour will update 
	existing records (upsert) rather than create duplicates, while 
	new hours are appended to preserve forecast history.

	latitude, longitude, elevation_m, and timezone are mountain-level attributes
	stored in silver.mountains and are not repeated here (3NF).

*/

insert into silver.hourly (
    mountain_id,
    forecast_date,
    forecast_hour,
    measured_at,
    weather_code,
    uv_index,
    is_day,
    visibility_m,
    cloud_cover_pct,
    freezing_level_height_m,
    rain_mm,
    showers_mm,
    snowfall_cm,
    snow_depth_m,
    precipitation_mm,
    precipitation_probability_pct,
    temperature_2m_celsius,
    apparent_temperature_celsius,
    relative_humidity_2m_pct,
    dew_point_2m_celsius,
    wind_gusts_10m_kmh,
    wind_speed_10m_kmh,
    wind_speed_80m_kmh,
    wind_direction_10m,
    wind_direction_80m,
    surface_pressure_hpa,
    create_date    
)
select distinct on (mountain_id,
                    ((hourly_json -> 'hourly' -> 'time' ->> idx)::timestamptz 
                          AT TIME ZONE (hourly_json ->> 'timezone'))::date,
                    ((hourly_json -> 'hourly' -> 'time' ->> idx)::timestamptz 
                          AT TIME ZONE (hourly_json ->> 'timezone'))::time)
    mountain_id,    
    ((hourly_json -> 'hourly' -> 'time' ->> idx)::timestamptz 
                          AT TIME ZONE (hourly_json ->> 'timezone'))::date     as forecast_date,
    ((hourly_json -> 'hourly' -> 'time' ->> idx)::timestamptz 
                          AT TIME ZONE (hourly_json ->> 'timezone'))::time     as forecast_hour,
    measured_at,    
    (hourly_json -> 'hourly' -> 'weather_code'              ->> idx)::int      as weather_code,
    (hourly_json -> 'hourly' -> 'uv_index'                  ->> idx)::numeric  as uv_index,
    (hourly_json -> 'hourly' -> 'is_day'                    ->> idx)::int  as is_day,
    (hourly_json -> 'hourly' -> 'visibility'                ->> idx)::numeric  as visibility_m,
    (hourly_json -> 'hourly' -> 'cloud_cover'               ->> idx)::int      as cloud_cover_pct,
    (hourly_json -> 'hourly' -> 'freezing_level_height'     ->> idx)::numeric  as freezing_level_height_m,
    (hourly_json -> 'hourly' -> 'rain'                      ->> idx)::numeric  as rain_mm,
    (hourly_json -> 'hourly' -> 'showers'                   ->> idx)::numeric  as showers_mm,
    (hourly_json -> 'hourly' -> 'snowfall'                  ->> idx)::numeric  as snowfall_cm,
    (hourly_json -> 'hourly' -> 'snow_depth'                ->> idx)::numeric  as snow_depth_m,
    (hourly_json -> 'hourly' -> 'precipitation'             ->> idx)::numeric  as precipitation_mm,
    (hourly_json -> 'hourly' -> 'precipitation_probability' ->> idx)::numeric  as precipitation_probability_pct,
    (hourly_json -> 'hourly' -> 'temperature_2m'            ->> idx)::numeric  as temperature_2m_celsius,
    (hourly_json -> 'hourly' -> 'apparent_temperature'      ->> idx)::numeric  as apparent_temperature_celsius,
    (hourly_json -> 'hourly' -> 'relative_humidity_2m'      ->> idx)::int      as relative_humidity_2m_pct,
    (hourly_json -> 'hourly' -> 'dew_point_2m'              ->> idx)::numeric  as dew_point_2m_celsius,
    (hourly_json -> 'hourly' -> 'wind_gusts_10m'            ->> idx)::numeric  as wind_gusts_10m_kmh,
    (hourly_json -> 'hourly' -> 'wind_speed_10m'            ->> idx)::numeric  as wind_speed_10m_kmh,
    (hourly_json -> 'hourly' -> 'wind_speed_80m'            ->> idx)::numeric  as wind_speed_80m_kmh,
    (hourly_json -> 'hourly' -> 'wind_direction_10m'        ->> idx)::int      as wind_direction_10m,
    (hourly_json -> 'hourly' -> 'wind_direction_80m'        ->> idx)::int      as wind_direction_80m,
    (hourly_json -> 'hourly' -> 'surface_pressure'          ->> idx)::numeric  as surface_pressure_hpa,
    create_date::timestamp                                                     as create_date
from bronze.hourly_stg
cross join lateral generate_series(
    0,
    jsonb_array_length(hourly_json -> 'hourly' -> 'time') - 1
) as idx
where create_date::timestamp > coalesce(
    (select max(create_date::timestamp) from silver.hourly),
    '1900-01-01'::timestamp
)
order by mountain_id,
         forecast_date, 
         forecast_hour,
         create_date desc
on conflict (mountain_id, forecast_date, forecast_hour)
do update set
    measured_at                   = excluded.measured_at,
    weather_code                  = excluded.weather_code,
    uv_index                      = excluded.uv_index,
    is_day                        = excluded.is_day,
    visibility_m                  = excluded.visibility_m,
    cloud_cover_pct               = excluded.cloud_cover_pct,
    freezing_level_height_m       = excluded.freezing_level_height_m,
    rain_mm                       = excluded.rain_mm,
    showers_mm                    = excluded.showers_mm,
    snowfall_cm                   = excluded.snowfall_cm,
    snow_depth_m                  = excluded.snow_depth_m,
    precipitation_mm              = excluded.precipitation_mm,
    precipitation_probability_pct = excluded.precipitation_probability_pct,
    temperature_2m_celsius        = excluded.temperature_2m_celsius,
    apparent_temperature_celsius  = excluded.apparent_temperature_celsius,
    relative_humidity_2m_pct      = excluded.relative_humidity_2m_pct,
    dew_point_2m_celsius          = excluded.dew_point_2m_celsius,
    wind_gusts_10m_kmh            = excluded.wind_gusts_10m_kmh,
    wind_speed_10m_kmh            = excluded.wind_speed_10m_kmh,
    wind_speed_80m_kmh            = excluded.wind_speed_80m_kmh,
    wind_direction_10m            = excluded.wind_direction_10m,
    wind_direction_80m            = excluded.wind_direction_80m,
    surface_pressure_hpa          = excluded.surface_pressure_hpa,
    create_date                   = excluded.create_date
where excluded.create_date > silver.hourly.create_date;
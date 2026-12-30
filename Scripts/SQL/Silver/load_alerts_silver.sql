/*

Script Purpose:
	Inserting bronze.alerts_stg data into silver layer with constraints for idempotency.

Notes:
	This table contains an active and historical alert record.

	Latitude and longitude are mountain-level attributes stored in silver.mountains
	and are not repeated here (3NF).

*/

insert into silver.alerts (
    mountain_id,  
    sender_name, 
    event_name, 
    start_time, 
    end_time, 
    description, 
    alert_tags,
    create_date
    )
select distinct on (mountain_id, sender_name, event_name, start_time)
    mountain_id,
    alert_json ->> 'sender_name'                                       				as sender_name,
    alert_json ->> 'event'                                             				as event_name,
    to_timestamp((alert_json ->> 'start')::bigint)	                                as start_time,
    to_timestamp((alert_json ->> 'end')::bigint) 	 	                            as end_time,
    alert_json ->> 'description'                                       				as description,
    alert_json -> 'tags'                                               				as alert_tags,
    create_date::timestamp                                                          as create_date
from bronze.alerts_stg
where alert_json is not null
order by mountain_id, sender_name, event_name, start_time,
         bronze.alerts_stg.create_date desc
on conflict (mountain_id, sender_name, event_name, start_time) do update set
    end_time    = excluded.end_time,
    description = excluded.description,
    alert_tags  = excluded.alert_tags,
    create_date = excluded.create_date
where excluded.create_date >= silver.alerts.create_date;
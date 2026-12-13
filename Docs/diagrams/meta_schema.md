# Meta Layer Schema Documentation

## Overview

The Meta layer stores the API calls made to the data sources and the task instances ran from the DAGs in Apache Airflow.

---

### `meta.api_call_log`
Audit log tracking every outbound API call made by ingestion scripts. Used for monitoring call volume, latency, and failure rates.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `call_id` | SERIAL | PRIMARY KEY | Auto-incrementing row ID |
| `create_date` | TIMESTAMPTZ | NOT NULL, DEFAULT NOW() | Timestamp of the API call (MT) |
| `source` | VARCHAR(50) | NOT NULL | API name (e.g. 'openmeteo', 'openweather') |
| `endpoint` | VARCHAR(200) | NOT NULL | Full API endpoint URL |
| `mountain_id` | INT | | Mountain identifier (NULL for non-summit calls) |
| `status_code` | INT | | HTTP status code (NULL if request threw an exception) |
| `response_time` | INT | | Round-trip response time in milliseconds |
| `success` | BOOLEAN | NOT NULL | True if status 200, False otherwise |
| `error_message` | TEXT | | Error details (NULL on success) |

---

### `meta.task_instances`
This table stores the logs that come from each task in a DAG. 

| Column | Type | Constraints | Description |
|---|---|---|---|
| `task_id` |   |   |  |
| `dag_id` |   |  |  |
| `dag_run_id` |    |   |  |
| `state` |  |  | |
| `start_date` |  | |  |
| `end_date` |  | |  |
| `duration` |  | |  |
| `retry_attempts` |  | |  |
| `operator_name` |  | |  |
| `task_instance_id` |  | |  |
| `create_date` |  | |  |

---
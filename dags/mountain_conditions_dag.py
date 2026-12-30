from airflow import DAG
from airflow.operators.bash import BashOperator
from datetime import datetime, timedelta
from airflow.providers.smtp.notifications.smtp import SmtpNotifier
import pendulum
#from airflow.models import Variable

# ===============================================================================================
# This DAG runs all ETL python scripts as tasks. 
# Extracts weather data from OpenMeteo & OpenWeather APIs, transforms to silver layer
# Schedule: Daily @ 1am Mountain Time
# Retries: 2 attempts with 5-minute delay
#   > note: scripts already contain 3 retries with delays between each mountain_id call
#   > 5-minute delay is to prevent calling API too hard
# =================================================================================================

etl_path = "/opt/airflow/scripts/Python"

# Email Notif.
def notify(status):
    return SmtpNotifier(
        smtp_conn_id="smtp_default",
        from_email="tavishk4@gmail.com",
        to="tavishk4@gmail.com",
        subject=f"{{{{ dag.dag_id }}}}: {status}",
        html_content=(
            f"Run {{{{ run_id }}}} finished with status: {status}<br>"
            "Sent: {{ macros.datetime.now(macros.dateutil.tz.gettz('America/Denver'))"
            ".strftime('%Y-%m-%d %I:%M %p %Z') }}"
        ),
    )

# Error Logs
task_failed = SmtpNotifier(
    smtp_conn_id="smtp_default",
    from_email="tavishk4@gmail.com",
    to="tavishk4@gmail.com",
    subject="{{ dag.dag_id }}: task {{ ti.task_id }} FAILED",
    html_content=(
        "Run: {{ run_id }}<br>"
        "Error: {{ exception }}<br>"
        '<a href="{{ ti.log_url }}">View full log</a>'
    ),
)

default_args = {
    'owner': 'tavish',
    'retries': 2,
    'retry_delay': timedelta(minutes=5),
    'email_on_failure': False, 
    'email_on_retry': False,
    'on_failure_callback': task_failed,
}


with DAG(
    dag_id="mountain_conditions_pipeline",
    default_args=default_args,
    description="ETL pipeline for Utah mountain weather conditions",
    on_success_callback=notify("SUCCESS"),
    start_date=pendulum.datetime(2025, 1, 1, tz="America/Denver"),
    schedule="0 1 * * *", #1am Utah Time, MST or MDT
    catchup=False,
    tags=['weather', 'etl', 'mountains']
) as dag:
    

    # EXTRACT & LOAD TO BRONZE

    #loading bronze.mountains_stg to silver
    load_mountains_task = BashOperator(
        task_id="load_mountains_silver",
        bash_command='psql -h host.docker.internal -U tavishk17 -d utahmountains -f "/opt/airflow/scripts/SQL/Silver/load_mountains_silver.sql"',
        env={'PGPASSWORD': '{{ var.value.password }}'}
    )

    #loading master_mountains.csv from bronze
    master_mountains_task = BashOperator(
        task_id="load_master_mountains",
        bash_command=f'python "{etl_path}/load_master_mountains.py"'
    )

    daily_forecast_task = BashOperator(
        task_id="om_daily_etl",
        bash_command=f'python "{etl_path}/extract_load_daily_forecast.py"'
    )

    openmeteo_hourly_task = BashOperator(
        task_id="om_hourly_etl",
        bash_command=f'python "{etl_path}/extract_load_hourly_forecast.py"'
    )

    openweather_alerts_task = BashOperator(
        task_id="ow_alerts_etl",
        bash_command=f'python "{etl_path}/extract_load_alerts.py"'
    )

    # LOAD/TRANSFORM TO SILVER LAYER
    load_daily_forecast_task = BashOperator(
        task_id="load_daily_forecast_silver",
        bash_command='psql -h host.docker.internal -U tavishk17 -d utahmountains -f "/opt/airflow/scripts/SQL/Silver/load_daily_forecast_silver.sql"',
        env={'PGPASSWORD': '{{ var.value.password }}'}
    )
    
    load_hourly_task = BashOperator(
        task_id="load_hourly_silver",
        bash_command='psql -h host.docker.internal -U tavishk17 -d utahmountains -f "/opt/airflow/scripts/SQL/Silver/load_hourly_forecast_silver.sql"',
        env={'PGPASSWORD': '{{ var.value.password }}'}
    )

    load_alerts_task = BashOperator(
        task_id="load_alerts_silver",
        bash_command='psql -h host.docker.internal -U tavishk17 -d utahmountains -f "/opt/airflow/scripts/SQL/Silver/load_alerts_silver.sql"',
        env={'PGPASSWORD': '{{ var.value.password }}'}
    )

    # ====================
    # TASK DEPENDENCIES
    # ====================

    # Run Bronze tasks sequentially (prevent hitting the API too hard)
    load_mountains_task >> master_mountains_task >> daily_forecast_task >> openmeteo_hourly_task >> openweather_alerts_task
    
    # After all bronze loads complete, silver transforms run in parallel
    openweather_alerts_task >> [
        load_daily_forecast_task,
        load_hourly_task,
        load_alerts_task,
    ]
    


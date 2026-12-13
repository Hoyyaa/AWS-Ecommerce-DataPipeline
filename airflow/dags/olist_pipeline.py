"""Daily pipeline: Postgres -> S3 Bronze -> Redshift raw -> dbt marts.

A failing task (including a reconciliation mismatch or a dbt test) stops the run,
so the marts are never rebuilt from data that did not pass the checks before it.
"""

from datetime import datetime, timedelta

from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import DAG, chain

PYTHON = "/home/airflow/pipeline-venv/bin/python"
DBT = "/home/airflow/pipeline-venv/bin/dbt"
DBT_DIRS = "--project-dir /opt/project/dbt --profiles-dir /opt/project/dbt"

with DAG(
    dag_id="olist_pipeline",
    schedule="@daily",
    start_date=datetime(2026, 12, 1),
    catchup=False,
    max_active_runs=1,  # two runs at once would overwrite the same S3 files
    default_args={"retries": 1, "retry_delay": timedelta(minutes=1)},
) as dag:
    commands = {
        "export_to_bronze": f"{PYTHON} /opt/project/scripts/export_to_bronze.py",
        "check_bronze": f"{PYTHON} /opt/project/scripts/check_bronze.py",
        "load_redshift": f"{PYTHON} /opt/project/scripts/load_redshift.py",
        "dbt_run": f"{DBT} run {DBT_DIRS}",
        "dbt_test": f"{DBT} test {DBT_DIRS}",
    }
    chain(*[BashOperator(task_id=task, bash_command=cmd) for task, cmd in commands.items()])

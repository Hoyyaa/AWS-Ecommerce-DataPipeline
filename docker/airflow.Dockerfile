FROM apache/airflow:3.4.1-python3.12

# The pipeline's libraries (boto3, pyarrow, dbt) live in their own virtualenv,
# so their versions never clash with Airflow's.
COPY requirements.txt /tmp/requirements.txt
RUN python -m venv /home/airflow/pipeline-venv \
    && /home/airflow/pipeline-venv/bin/pip install --no-cache-dir -r /tmp/requirements.txt

# Olist E-commerce Data Platform on AWS

A batch ELT pipeline that moves e-commerce data from an operational Postgres database into a
Redshift star schema, checks the numbers at every step, and serves them to Power BI.

**Stack:** Postgres, Python, Amazon S3, Athena, Redshift Serverless, dbt, Airflow, Docker, Power BI

## Contents

- [Business problem](#business-problem)
- [Architecture](#architecture)
- [Challenges and solutions](#challenges-and-solutions)
- [Data model](#data-model)
- [Data quality](#data-quality)
- [Orchestration](#orchestration)
- [Dashboard](#dashboard)
- [How to run](#how-to-run)
- [Project structure](#project-structure)
- [Scaling considerations](#scaling-considerations)

## Business problem

An online marketplace runs its reports directly on the operational database. Reports are slow and
hard to trust. This project builds a separate analytics platform to answer one question:

> How do late deliveries affect review scores, and are they driven by sellers or by shipping routes (states)?

The data is the public [Olist Brazilian E-commerce dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce):
9 CSV files, about 1.55 million rows, loaded into Postgres to act as the source system.

### First finding

| Delivery | Delivered orders | Average review score |
|---|---:|---:|
| On time or early | 89,941 | 4.29 |
| 1-3 days late | 1,870 | 3.29 |
| 4-7 days late | 1,802 | 2.11 |
| 8+ days late | 2,863 | 1.70 |

6.8% of delivered orders arrived after the estimated date, and their scores drop sharply as the delay grows.

## Architecture

![Architecture](docs/images/architecture.png)

| Layer | Tool | What happens |
|---|---|---|
| Source | Postgres 16 (Docker) | Operational data, schema `src` |
| Bronze | Python, Amazon S3 | Tables exported as Parquet, plus a manifest with row counts and money totals |
| Check | Amazon Athena | S3 files are compared with the manifest |
| Raw | Redshift Serverless | `COPY` from Parquet |
| Transform | dbt | `staging` > `intermediate` > `marts` |
| Orchestration | Airflow 3 (Docker) | Runs the steps daily and stops on any failure |
| Reporting | Power BI | Reads the `marts` schema |

## Challenges and solutions

| Challenge | Solution |
|---|---|
| Source data changes, so there is no fixed "correct" row count | Each export measures counts and totals in one `REPEATABLE READ` snapshot and writes them to `_manifest.json`. Later layers are compared with that manifest |
| A half-finished load would leave wrong numbers in the warehouse | All 9 tables are loaded in one transaction. Any mismatch rolls everything back |
| Running the pipeline twice must not duplicate data | Truncate-and-load (`DELETE` + insert, so it can roll back) |
| Joining order items with payments multiplies revenue | Items, payments and reviews are aggregated to one row per order before joining |
| Repeat customers get a new `customer_id` for each order | `dim_customer` is keyed on `customer_unique_id` |
| `review_id` is not unique | The review grain is `(review_id, order_id)`; scores are averaged per order |
| Some orders are not delivered yet | `delay_days` and `is_late` stay empty for them instead of counting as on time |

## Data model

```mermaid
erDiagram
    dim_customer ||--o{ fact_orders : customer_unique_id
    dim_date     ||--o{ fact_orders : order_date
    dim_customer ||--o{ fact_order_items : customer_unique_id
    dim_date     ||--o{ fact_order_items : order_date
    dim_seller   ||--o{ fact_order_items : seller_id
    dim_product  ||--o{ fact_order_items : product_id
```

| Table | Grain |
|---|---|
| `fact_orders` | One row per order: totals, review score, delay |
| `fact_order_items` | One row per item in an order: price, freight |
| `dim_customer` | One row per unique customer |
| `dim_seller` | One row per seller |
| `dim_product` | One row per product |
| `dim_date` | One row per day |

Geolocation is loaded into the raw layer but not modelled: delivery analysis is done at state level,
which the customer and seller dimensions already provide.

### Data lineage

![dbt lineage graph](docs/images/data-lineage.png)

## Data quality

Numbers are reconciled across three points: **Postgres, S3 and Redshift**.

1. **Export:** each Parquet file is read back and compared with the count and totals from Postgres.
2. **Bronze:** Athena queries S3 and compares the result with the manifest (`scripts/check_bronze.py`).
3. **Load:** row counts and money totals in Redshift must match the manifest before the commit.
4. **Transform:** dbt tests (`unique`, `not_null`, `relationships`, `accepted_values`) and two custom
   tests check that revenue and order count in the marts still match the raw layer.

## Orchestration

One Airflow DAG, `olist_pipeline`, runs daily:

`export_to_bronze` > `check_bronze` > `load_redshift` > `dbt_run` > `dbt_test`

A failed task stops the run, so later steps never use data that did not pass.

![Airflow DAG](docs/images/airflow-dag.png)

## Dashboard

Power BI, three pages (in progress).

**Sales:** revenue and orders over time and by category

![Sales page](docs/images/dashboard-sales.png)

**Delivery and reviews:** late rate and review score by delay

![Delivery page](docs/images/dashboard-delivery.png)

**Sellers and states:** where the delays come from

![Sellers and states page](docs/images/dashboard-sellers.png)

## How to run

### Requirements

- Docker and Python 3.12
- An AWS account with an S3 bucket, a Redshift Serverless workgroup (with a default IAM role that can
  read the bucket) and an AWS CLI profile. All AWS resources must be in the same region
- The Olist CSV files in `data/`

AWS resources cost money. Set an AWS Budget before you start.

### 1. Configure

```bash
cp .env.example .env
```

```bash
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
```

Fill in `.env`. If you use your own bucket, also replace the bucket name in `sql/athena/`.

Create `dbt/profiles.yml` (not committed):

```yaml
olist_analytics:
  target: dev
  outputs:
    dev:
      type: redshift
      method: database
      host: "{{ env_var('DBT_REDSHIFT_HOST') }}"
      user: "{{ env_var('DBT_REDSHIFT_USER') }}"
      password: "{{ env_var('DBT_REDSHIFT_PASSWORD') }}"
      port: 5439
      dbname: dev
      schema: staging
      threads: 4
```

```bash
.venv/bin/dbt deps --project-dir dbt --profiles-dir dbt
```

### 2. Load the source database

```bash
docker compose --env-file .env -f docker/docker-compose.yml up -d
```

```bash
docker exec olist-source-db psql -U olist -d olist -f /sql/create_source_tables.sql
```

```bash
docker exec olist-source-db psql -U olist -d olist -f /sql/load_source_data.sql
```

### 3. Create the tables in AWS (once)

- Athena: run the statements in `sql/athena/create_bronze_tables.sql` one at a time.
- Redshift Query Editor v2: run `sql/redshift/create_raw_tables.sql`.

### 4. Run the pipeline

Open Airflow at http://localhost:8080 (user `admin`), then unpause and trigger `olist_pipeline`.
The password is printed by:

```bash
docker exec olist-airflow cat /opt/airflow/simple_auth_manager_passwords.json.generated
```

## Project structure

```
airflow/dags/   Airflow DAG
dbt/            dbt models and tests
docker/         Docker Compose and Airflow image
docs/images/    Images used in this README
scripts/        Export, check and load scripts (Python)
sql/            Source, Athena and Redshift SQL
```

## Scaling considerations

If the data grew 100 times:

- Export only new and changed rows using a watermark, and partition S3 by date.
- `COPY` only new partitions into a staging table, then `MERGE`.
- Make the large fact tables dbt incremental models and choose sort and distribution keys.
- Keep cold data in S3 and query it with Redshift Spectrum or Athena.
- Run Airflow on a server (for example Amazon MWAA), keep passwords in AWS Secrets Manager and deploy with CI/CD.

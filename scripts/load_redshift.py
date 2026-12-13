"""Load the S3 Bronze Parquet files into Redshift schema raw (truncate-and-load).

Steps:
  1. Check S3 against the manifest (scripts/check_bronze.py); stop if it differs.
  2. In ONE transaction, for every table: COPY the Parquet file into a temp table,
     replace the rows in raw, and compare row count and money totals with the manifest.
  3. Commit only if every table matches; otherwise roll back and keep the old data.

The tables must exist first: sql/redshift/create_raw_tables.sql.

Usage:
    python scripts/load_redshift.py
"""

import json
import os
import sys
from datetime import datetime, timezone
from decimal import Decimal

import boto3
import psycopg2

import check_bronze


def load_table(cur, table, source_file, loaded_at):
    """Replace the content of raw.<table> with the Parquet file."""
    cur.execute(
        """
        select column_name from information_schema.columns
        where table_schema = 'raw' and table_name = %s and left(column_name, 1) <> '_'
        order by ordinal_position
        """,
        (table,),
    )
    columns = ", ".join(row[0] for row in cur.fetchall())
    if not columns:
        raise RuntimeError(f"raw.{table} not found: run sql/redshift/create_raw_tables.sql first")

    cur.execute(f'create temp table tmp_{table} as select {columns} from "raw".{table} where false')
    cur.execute(f"copy tmp_{table} from '{source_file}' iam_role default format as parquet")
    # DELETE, not TRUNCATE: TRUNCATE commits immediately in Redshift and could not be rolled back.
    cur.execute(f'delete from "raw".{table}')
    cur.execute(
        f'insert into "raw".{table} select {columns}, %s, %s from tmp_{table}',
        (loaded_at, source_file),
    )


def table_values(cur, table, money_columns):
    """Row count and money totals of raw.<table>, keyed like check_bronze.expected_values."""
    sums = "".join(f", sum({c})" for c in money_columns)
    cur.execute(f'select count(*){sums} from "raw".{table}')
    rows, *totals = cur.fetchone()
    values = {(table, "rows"): Decimal(rows)}
    values.update({(table, c): total for c, total in zip(money_columns, totals)})
    return values


def main():
    check_bronze.main()  # also loads .env; exits with code 1 if S3 does not match the manifest

    bucket = os.environ["S3_BUCKET"]
    prefix = os.getenv("S3_BRONZE_PREFIX", "bronze")
    s3 = boto3.Session(profile_name=os.getenv("AWS_PROFILE")).client("s3")
    manifest = json.load(s3.get_object(Bucket=bucket, Key=f"{prefix}/_manifest.json")["Body"])
    expected = check_bronze.expected_values(manifest)
    loaded_at = datetime.now(timezone.utc).replace(tzinfo=None)

    conn = psycopg2.connect(
        host=os.environ["DBT_REDSHIFT_HOST"],
        port=5439,
        dbname="dev",
        user=os.environ["DBT_REDSHIFT_USER"],
        password=os.environ["DBT_REDSHIFT_PASSWORD"],
        connect_timeout=30,
    )
    try:
        with conn.cursor() as cur:
            actual = {}
            for table, stats in manifest["tables"].items():
                load_table(cur, table, f"s3://{bucket}/{prefix}/{table}/{table}.parquet", loaded_at)
                actual.update(table_values(cur, table, list(stats["sums"])))
                print(f"loaded raw.{table}: {actual[table, 'rows']} rows")

        wrong = [key for key in expected if expected[key] != actual.get(key)]
        if wrong:
            for key in wrong:
                print(f"FAIL  {key[0]} {key[1]}: manifest={expected[key]} redshift={actual.get(key)}")
            sys.exit("Redshift does not match the manifest: rolled back")
        conn.commit()
        print(f"committed: {len(expected)} checks match the manifest")
    finally:
        conn.close()  # closing without commit rolls everything back


if __name__ == "__main__":
    main()

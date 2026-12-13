"""Check that the Bronze layer in S3 matches the manifest written by the export.

Runs sql/athena/check_bronze_row_counts.sql in Athena, compares row counts and
money totals with s3://<bucket>/bronze/_manifest.json, and exits with code 1 on
any difference.

Usage:
    python scripts/check_bronze.py
"""

import json
import os
import sys
import time
from decimal import Decimal
from pathlib import Path

import boto3
from dotenv import load_dotenv

REPO_ROOT = Path(__file__).resolve().parents[1]
QUERY_FILE = REPO_ROOT / "sql" / "athena" / "check_bronze_row_counts.sql"


def run_query(athena, sql, output):
    """Run one Athena query, wait for it, and return its rows without the header."""
    query_id = athena.start_query_execution(
        QueryString=sql,
        WorkGroup="primary",
        ResultConfiguration={"OutputLocation": output},
    )["QueryExecutionId"]
    while True:
        status = athena.get_query_execution(QueryExecutionId=query_id)["QueryExecution"]["Status"]
        if status["State"] not in ("QUEUED", "RUNNING"):
            break
        time.sleep(1)
    if status["State"] != "SUCCEEDED":
        raise RuntimeError(f"Athena query {status['State']}: {status.get('StateChangeReason')}")
    rows = athena.get_query_results(QueryExecutionId=query_id)["ResultSet"]["Rows"]
    return [[cell.get("VarCharValue") for cell in row["Data"]] for row in rows[1:]]


def expected_values(manifest):
    """{(table, metric): value} as measured in Postgres at export time."""
    values = {}
    for table, stats in manifest["tables"].items():
        values[table, "rows"] = Decimal(stats["rows"])
        for column, total in stats["sums"].items():
            values[table, column] = Decimal(total)
    return values


def actual_values(rows):
    """Same shape, built from the Athena result (table, row_count, money_column, money_total)."""
    values = {}
    for table, row_count, column, total in rows:
        values[table, "rows"] = Decimal(row_count)
        if column:
            values[table, column] = Decimal(total) if total is not None else None
    return values


def main():
    load_dotenv(REPO_ROOT / ".env")
    bucket = os.getenv("S3_BUCKET")
    if not bucket:
        sys.exit("S3_BUCKET is not set in .env")
    prefix = os.getenv("S3_BRONZE_PREFIX", "bronze")

    session = boto3.Session(
        profile_name=os.getenv("AWS_PROFILE"),
        region_name=os.getenv("AWS_REGION", "ap-southeast-1"),
    )
    body = session.client("s3").get_object(Bucket=bucket, Key=f"{prefix}/_manifest.json")["Body"]
    manifest = json.load(body)
    rows = run_query(session.client("athena"), QUERY_FILE.read_text(), f"s3://{bucket}/athena-results/")

    expected = expected_values(manifest)
    actual = actual_values(rows)
    failures = 0
    print(f"manifest extracted at {manifest['extracted_at']}")
    for key in sorted(expected.keys() | actual.keys()):
        want, got = expected.get(key), actual.get(key)
        ok = want == got
        failures += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {key[0]:34} {key[1]:14} manifest={want}  s3={got}")

    if failures:
        sys.exit(f"{failures} check(s) failed")
    print(f"all {len(expected)} checks passed")


if __name__ == "__main__":
    main()

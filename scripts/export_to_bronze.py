import argparse
import json
import logging
import os
from datetime import datetime, timezone
from pathlib import Path

import boto3
import psycopg2
import pyarrow as pa
import pyarrow.compute as pc
import pyarrow.parquet as pq
from dotenv import load_dotenv

REPO_ROOT = Path(__file__).resolve().parents[1]
LOCAL_DIR = REPO_ROOT / "data" / "bronze"
BATCH_SIZE = 50_000
TABLES = [
    "customers",
    "geolocation",
    "orders",
    "order_items",
    "order_payments",
    "order_reviews",
    "products",
    "sellers",
    "product_category_name_translation",
]

log = logging.getLogger("export_to_bronze")


def arrow_type(pg_type, precision, scale):
    """Postgres column type -> Parquet column type, set explicitly (no guessing)."""
    if pg_type == "text":
        return pa.string()  # keeps leading zeros in zip codes
    if pg_type == "integer":
        return pa.int32()
    if pg_type == "double precision":
        return pa.float64()
    if pg_type == "numeric":
        return pa.decimal128(precision, scale)  # money stays exact
    if pg_type == "timestamp without time zone":
        return pa.timestamp("us")  # Redshift COPY cannot read nanoseconds
    raise ValueError(f"No Parquet type for Postgres type '{pg_type}'")


def table_schema(cur, table):
    cur.execute(
        """
        select column_name, data_type, numeric_precision, numeric_scale
        from information_schema.columns
        where table_schema = 'src' and table_name = %s
        order by ordinal_position
        """,
        (table,),
    )
    return pa.schema([pa.field(name, arrow_type(t, p, s)) for name, t, p, s in cur.fetchall()])


def export_table(conn, table, path):
    """Write src.<table> to a Parquet file and return its row count and money totals
    as read from Postgres. Fails if the file does not match."""
    with conn.cursor() as cur:
        schema = table_schema(cur, table)
        money = [f.name for f in schema if pa.types.is_decimal(f.type)]
        sums_sql = "".join(f", sum({c})" for c in money)
        cur.execute(f"select count(*){sums_sql} from src.{table}")
        rows, *sums = cur.fetchone()
    expected = {"rows": rows, "sums": dict(zip(money, sums))}

    # Server-side (named) cursor: rows arrive in batches, so 1M rows never sit in memory at once.
    path.parent.mkdir(parents=True, exist_ok=True)
    with conn.cursor(name=f"export_{table}") as cur, pq.ParquetWriter(path, schema) as writer:
        cur.execute(f"select {', '.join(schema.names)} from src.{table}")
        while batch := cur.fetchmany(BATCH_SIZE):
            columns = [pa.array(col, type=f.type) for col, f in zip(zip(*batch), schema)]
            writer.write_batch(pa.RecordBatch.from_arrays(columns, schema=schema))

    data = pq.read_table(path)
    actual = {"rows": data.num_rows, "sums": {c: pc.sum(data[c]).as_py() for c in money}}
    if actual != expected:
        raise ValueError(f"{table}: Parquet {actual} does not match Postgres {expected}")
    return expected


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--local-only", action="store_true", help="skip the S3 upload")
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")

    load_dotenv(REPO_ROOT / ".env")
    bucket = os.getenv("S3_BUCKET")
    prefix = os.getenv("S3_BRONZE_PREFIX", "bronze")
    if not args.local_only and not bucket:
        raise SystemExit("S3_BUCKET is not set in .env (or use --local-only)")
    s3 = None if args.local_only else boto3.Session(profile_name=os.getenv("AWS_PROFILE")).client("s3")

    conn = psycopg2.connect(
        host=os.environ["SOURCE_PG_HOST"],
        port=os.environ["SOURCE_PG_PORT"],
        dbname=os.environ["SOURCE_PG_DB"],
        user=os.environ["SOURCE_PG_USER"],
        password=os.environ["SOURCE_PG_PASSWORD"],
    )
    # One read-only snapshot for all tables, so every count and total is consistent.
    conn.set_session(isolation_level="REPEATABLE READ", readonly=True)

    manifest = {"extracted_at": datetime.now(timezone.utc).isoformat(), "tables": {}}
    try:
        for table in TABLES:
            path = LOCAL_DIR / table / f"{table}.parquet"
            stats = export_table(conn, table, path)
            log.info("%s: %s rows, Parquet matches Postgres", table, f"{stats['rows']:,}")
            if s3:
                s3.upload_file(str(path), bucket, f"{prefix}/{table}/{table}.parquet")
            manifest["tables"][table] = {"rows": stats["rows"], "sums": {c: str(v) for c, v in stats["sums"].items()}}
    finally:
        conn.close()

    manifest["total_rows"] = sum(t["rows"] for t in manifest["tables"].values())
    body = json.dumps(manifest, indent=2)
    (LOCAL_DIR / "manifest.json").write_text(body)
    if s3:  # uploaded last: if the manifest is there, every table was uploaded
        s3.put_object(Bucket=bucket, Key=f"{prefix}/_manifest.json", Body=body)
    log.info("done: %s rows%s", f"{manifest['total_rows']:,}", "" if s3 else " (local only, nothing uploaded)")


if __name__ == "__main__":
    main()

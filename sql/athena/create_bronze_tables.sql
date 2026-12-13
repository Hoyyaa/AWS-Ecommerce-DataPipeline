-- Athena tables over the Bronze Parquet files written by scripts/export_to_bronze.py.
-- External tables only describe the files: dropping one never deletes data in S3.
-- Safe to re-run. Athena runs one statement at a time, so run them one by one.

create database if not exists olist_bronze;

drop table if exists olist_bronze.customers;
create external table olist_bronze.customers (
    customer_id              string,
    customer_unique_id       string,
    customer_zip_code_prefix string,
    customer_city            string,
    customer_state           string
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/customers/';

drop table if exists olist_bronze.geolocation;
create external table olist_bronze.geolocation (
    geolocation_zip_code_prefix string,
    geolocation_lat             double,
    geolocation_lng             double,
    geolocation_city            string,
    geolocation_state           string
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/geolocation/';

drop table if exists olist_bronze.orders;
create external table olist_bronze.orders (
    order_id                      string,
    customer_id                   string,
    order_status                  string,
    order_purchase_timestamp      timestamp,
    order_approved_at             timestamp,
    order_delivered_carrier_date  timestamp,
    order_delivered_customer_date timestamp,
    order_estimated_delivery_date timestamp
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/orders/';

drop table if exists olist_bronze.order_items;
create external table olist_bronze.order_items (
    order_id            string,
    order_item_id       int,
    product_id          string,
    seller_id           string,
    shipping_limit_date timestamp,
    price               decimal(10, 2),
    freight_value       decimal(10, 2)
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/order_items/';

drop table if exists olist_bronze.order_payments;
create external table olist_bronze.order_payments (
    order_id             string,
    payment_sequential   int,
    payment_type         string,
    payment_installments int,
    payment_value        decimal(10, 2)
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/order_payments/';

drop table if exists olist_bronze.order_reviews;
create external table olist_bronze.order_reviews (
    review_id               string,
    order_id                string,
    review_score            int,
    review_comment_title    string,
    review_comment_message  string,
    review_creation_date    timestamp,
    review_answer_timestamp timestamp
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/order_reviews/';

drop table if exists olist_bronze.products;
create external table olist_bronze.products (
    product_id                 string,
    product_category_name      string,
    product_name_lenght        int,
    product_description_lenght int,
    product_photos_qty         int,
    product_weight_g           int,
    product_length_cm          int,
    product_height_cm          int,
    product_width_cm           int
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/products/';

drop table if exists olist_bronze.sellers;
create external table olist_bronze.sellers (
    seller_id              string,
    seller_zip_code_prefix string,
    seller_city            string,
    seller_state           string
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/sellers/';

drop table if exists olist_bronze.product_category_name_translation;
create external table olist_bronze.product_category_name_translation (
    product_category_name         string,
    product_category_name_english string
)
stored as parquet
location 's3://olist-ecom-s3-bucket/bronze/product_category_name_translation/';

-- Redshift raw tables, loaded from S3 Bronze by scripts/load_redshift.py.
-- Run once. Column order matches the Parquet files (COPY maps columns by position);
-- _loaded_at and _source_file are filled by the load script.
--
-- WARNING: drops the existing raw tables. CASCADE also drops the dbt views built on
-- them, so run the load and then `dbt run` afterwards.

create schema if not exists "raw";

drop table if exists "raw".customers cascade;
create table "raw".customers (
    customer_id              varchar(256),
    customer_unique_id       varchar(256),
    customer_zip_code_prefix varchar(256),
    customer_city            varchar(256),
    customer_state           varchar(256),
    _loaded_at               timestamp,
    _source_file             varchar(512)
);

drop table if exists "raw".geolocation cascade;
create table "raw".geolocation (
    geolocation_zip_code_prefix varchar(256),
    geolocation_lat             double precision,
    geolocation_lng             double precision,
    geolocation_city            varchar(256),
    geolocation_state           varchar(256),
    _loaded_at                  timestamp,
    _source_file                varchar(512)
);

drop table if exists "raw".orders cascade;
create table "raw".orders (
    order_id                      varchar(256),
    customer_id                   varchar(256),
    order_status                  varchar(256),
    order_purchase_timestamp      timestamp,
    order_approved_at             timestamp,
    order_delivered_carrier_date  timestamp,
    order_delivered_customer_date timestamp,
    order_estimated_delivery_date timestamp,
    _loaded_at                    timestamp,
    _source_file                  varchar(512)
);

drop table if exists "raw".order_items cascade;
create table "raw".order_items (
    order_id            varchar(256),
    order_item_id       integer,
    product_id          varchar(256),
    seller_id           varchar(256),
    shipping_limit_date timestamp,
    price               decimal(10, 2),
    freight_value       decimal(10, 2),
    _loaded_at          timestamp,
    _source_file        varchar(512)
);

drop table if exists "raw".order_payments cascade;
create table "raw".order_payments (
    order_id             varchar(256),
    payment_sequential   integer,
    payment_type         varchar(256),
    payment_installments integer,
    payment_value        decimal(10, 2),
    _loaded_at           timestamp,
    _source_file         varchar(512)
);

drop table if exists "raw".order_reviews cascade;
create table "raw".order_reviews (
    review_id               varchar(256),
    order_id                varchar(256),
    review_score            integer,
    review_comment_title    varchar(1024),
    review_comment_message  varchar(4096),
    review_creation_date    timestamp,
    review_answer_timestamp timestamp,
    _loaded_at              timestamp,
    _source_file            varchar(512)
);

drop table if exists "raw".products cascade;
create table "raw".products (
    product_id                 varchar(256),
    product_category_name      varchar(256),
    product_name_lenght        integer,
    product_description_lenght integer,
    product_photos_qty         integer,
    product_weight_g           integer,
    product_length_cm          integer,
    product_height_cm          integer,
    product_width_cm           integer,
    _loaded_at                 timestamp,
    _source_file               varchar(512)
);

drop table if exists "raw".sellers cascade;
create table "raw".sellers (
    seller_id              varchar(256),
    seller_zip_code_prefix varchar(256),
    seller_city            varchar(256),
    seller_state           varchar(256),
    _loaded_at             timestamp,
    _source_file           varchar(512)
);

drop table if exists "raw".product_category_name_translation cascade;
create table "raw".product_category_name_translation (
    product_category_name         varchar(256),
    product_category_name_english varchar(256),
    _loaded_at                    timestamp,
    _source_file                  varchar(512)
);

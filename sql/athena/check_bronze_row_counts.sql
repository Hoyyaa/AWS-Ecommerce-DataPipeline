-- Row counts and money totals of the Bronze layer in S3, read through Athena.
-- Must equal sql/check_source_row_counts.sql (Postgres) and bronze/_manifest.json.

select 'customers' as table_name, count(*) as row_count, null as money_column, null as money_total from olist_bronze.customers
union all select 'geolocation',                       count(*), null,            null                                       from olist_bronze.geolocation
union all select 'orders',                            count(*), null,            null                                       from olist_bronze.orders
union all select 'order_items',                       count(*), 'price',         cast(sum(price) as varchar)                from olist_bronze.order_items
union all select 'order_items',                       count(*), 'freight_value', cast(sum(freight_value) as varchar)        from olist_bronze.order_items
union all select 'order_payments',                    count(*), 'payment_value', cast(sum(payment_value) as varchar)        from olist_bronze.order_payments
union all select 'order_reviews',                     count(*), null,            null                                       from olist_bronze.order_reviews
union all select 'products',                          count(*), null,            null                                       from olist_bronze.products
union all select 'sellers',                           count(*), null,            null                                       from olist_bronze.sellers
union all select 'product_category_name_translation', count(*), null,            null                                       from olist_bronze.product_category_name_translation
order by table_name, money_column;

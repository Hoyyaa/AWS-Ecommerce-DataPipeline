-- Load the 9 Olist CSV files (mounted read-only at /data) into schema src.
-- Idempotent: tables are emptied first, and everything runs in one transaction,
-- so a failure leaves the previous data untouched.

begin;

truncate
    src.customers,
    src.geolocation,
    src.orders,
    src.order_items,
    src.order_payments,
    src.order_reviews,
    src.products,
    src.sellers,
    src.product_category_name_translation;

copy src.customers                         from '/data/olist_customers_dataset.csv'          with (format csv, header true);
copy src.geolocation                       from '/data/olist_geolocation_dataset.csv'        with (format csv, header true);
copy src.orders                            from '/data/olist_orders_dataset.csv'             with (format csv, header true);
copy src.order_items                       from '/data/olist_order_items_dataset.csv'        with (format csv, header true);
copy src.order_payments                    from '/data/olist_order_payments_dataset.csv'     with (format csv, header true);
copy src.order_reviews                     from '/data/olist_order_reviews_dataset.csv'      with (format csv, header true);
copy src.products                          from '/data/olist_products_dataset.csv'           with (format csv, header true);
copy src.sellers                           from '/data/olist_sellers_dataset.csv'            with (format csv, header true);
copy src.product_category_name_translation from '/data/product_category_name_translation.csv' with (format csv, header true);

commit;

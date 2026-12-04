{{ config(materialized='view') }}

select
    trim(order_id) as order_id,
    order_item_id,
    trim(product_id) as product_id,
    trim(seller_id) as seller_id,
    shipping_limit_date,
    price,
    freight_value
from {{ source('raw', 'order_items') }}
select
    order_id,
    count(order_item_id)      as item_count,
    sum(price)                as total_item_value,
    sum(freight_value)        as total_freight_value
from {{ ref('stg_order_items') }}
group by order_id
select
    i.order_id,
    i.order_item_id,
    i.product_id,
    i.seller_id,
    o.customer_unique_id,
    o.purchased_at::date    as order_date,

    i.price,
    i.freight_value,

    o.is_late
from {{ ref('stg_order_items') }} i
join {{ ref('int_orders_enriched') }} o on i.order_id = o.order_id
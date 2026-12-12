with orders as (
    select * from {{ ref('stg_orders') }}
),

customers as (
    select * from {{ ref('stg_customers') }}
),

items as (
    select * from {{ ref('int_order_items_agg') }}
),

payments as (
    select * from {{ ref('int_order_payments_agg') }}
),

reviews as (
    select * from {{ ref('int_order_reviews_agg') }}
)

select
    o.order_id,
    o.order_status,
    c.customer_unique_id,
    c.state                             as customer_state,
    o.purchased_at,
    o.delivered_at,
    o.estimated_delivery_at,

    coalesce(i.item_count, 0)           as item_count,
    coalesce(i.total_item_value, 0)     as total_item_value,
    coalesce(i.total_freight_value, 0)  as total_freight_value,
    coalesce(p.total_payment, 0)        as total_payment,
    r.avg_review_score,

    -- null when not delivered yet
    datediff(day, o.estimated_delivery_at::date, o.delivered_at::date) as delay_days,
    o.delivered_at::date > o.estimated_delivery_at::date               as is_late

from orders o
left join customers c on o.customer_id = c.customer_id
left join items     i on o.order_id = i.order_id
left join payments  p on o.order_id = p.order_id
left join reviews   r on o.order_id = r.order_id
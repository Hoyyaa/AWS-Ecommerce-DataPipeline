select
    order_id,
    customer_unique_id,
    purchased_at::date      as order_date,
    customer_state,
    order_status,

    item_count,
    total_item_value,
    total_freight_value,
    total_payment,
    avg_review_score,

    delay_days,
    is_late
from {{ ref('int_orders_enriched') }}
{{ config(materialized='view') }}

select
    trim(order_id) as order_id,
    payment_sequential,
    trim(payment_type) as payment_type,
    payment_installments,
    cast(payment_value as decimal(18, 2)) as payment_value
from {{ source('raw', 'order_payments') }}
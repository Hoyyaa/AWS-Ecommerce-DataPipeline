-- Item count and revenue in the mart must equal raw.

with raw_data as (
    select count(*) as n, sum(price) as price, sum(freight_value) as freight
    from {{ source('raw', 'order_items') }}
),

mart as (
    select count(*) as n, sum(price) as price, sum(freight_value) as freight
    from {{ ref('fact_order_items') }}
)

select *
from raw_data, mart
where raw_data.n <> mart.n
   or raw_data.price <> mart.price
   or raw_data.freight <> mart.freight
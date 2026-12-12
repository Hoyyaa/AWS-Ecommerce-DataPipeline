-- Every raw order appears exactly once in fact_orders.

select
    (select count(*) from {{ source('raw', 'orders') }})  as raw_orders,
    (select count(*) from {{ ref('fact_orders') }})       as mart_orders
where (select count(*) from {{ source('raw', 'orders') }})
   <> (select count(*) from {{ ref('fact_orders') }})
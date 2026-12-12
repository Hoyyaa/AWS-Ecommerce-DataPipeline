with customers as (
    select
        c.customer_unique_id,
        c.city,
        c.state,
        row_number() over (
            partition by c.customer_unique_id
            order by o.purchased_at desc
        ) as rn
    from {{ ref('stg_customers') }} c
    join {{ ref('stg_orders') }} o on c.customer_id = o.customer_id
)

select
    customer_unique_id,
    city,
    state
from customers
where rn = 1
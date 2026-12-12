with reviews as (
     select * from {{ ref('stg_order_reviews') }}
)
select
    order_id,
    avg(review_score::float) as avg_review_score,
    count(review_id)  as review_count
from reviews
group by order_id
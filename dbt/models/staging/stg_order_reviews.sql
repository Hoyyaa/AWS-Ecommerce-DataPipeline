{{ config(materialized='view') }}

select
    trim(review_id) as review_id,
    trim(order_id) as order_id,
    review_score,
    trim(review_comment_title) as review_comment_title,
    trim(review_comment_message) as review_comment_message,
    review_creation_date,
    review_answer_timestamp
from {{ source('raw', 'order_reviews') }}
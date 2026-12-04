{{ config(materialized='view') }}

select
    trim(customer_id) as customer_id,
    trim(customer_unique_id) as customer_unique_id,
    trim(customer_zip_code_prefix) as customer_zip_code_prefix,
    trim(customer_city) as customer_city,
    trim(customer_state) as customer_state
from {{ source('raw', 'customers') }}

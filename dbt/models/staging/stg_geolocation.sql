with source as (
    select * from {{ source('raw', 'geolocation') }}
)

select
    geolocation_zip_code_prefix as zip_code_prefix,
    cast(geolocation_lat as double precision) as latitude,
    cast(geolocation_lng as double precision) as longitude,
    geolocation_city as city,
    geolocation_state as state
from source
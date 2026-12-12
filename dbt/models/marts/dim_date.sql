with days as (
    {{ dbt_utils.date_spine(
        datepart="day",
        start_date="cast('2016-01-01' as date)",
        end_date="cast('2019-01-01' as date)"
    ) }}
)

select
    cast(date_day as date)              as date_day,
    extract(year from date_day)::int    as year,
    extract(month from date_day)::int   as month,
    to_char(date_day, 'YYYY-MM')        as year_month,
    extract(dow from date_day)::int     as day_of_week
from days
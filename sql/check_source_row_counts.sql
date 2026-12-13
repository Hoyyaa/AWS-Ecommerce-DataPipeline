select 
    'customers' as table_name, 
    count(*) as row_count 
from src.customers
union all select 'geolocation',                       count(*) from src.geolocation
union all select 'orders',                            count(*) from src.orders
union all select 'order_items',                       count(*) from src.order_items
union all select 'order_payments',                    count(*) from src.order_payments
union all select 'order_reviews',                     count(*) from src.order_reviews
union all select 'products',                          count(*) from src.products
union all select 'sellers',                           count(*) from src.sellers
union all select 'product_category_name_translation', count(*) from src.product_category_name_translation
order by table_name;

select
    p.product_id,
    coalesce(t.category_name_en, p.category_name_pt, 'unknown') as category_name,
    p.weight_g
from {{ ref('stg_products') }} p
left join {{ ref('stg_product_category_name_translation') }} t
    on p.category_name_pt = t.category_name_pt
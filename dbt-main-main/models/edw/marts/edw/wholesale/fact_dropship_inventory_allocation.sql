/*
Purpose: Drop ship inventory allocation fact table to track allocation creation and unit consumption over time.
Source: stg_mif__jc_dropship_control
Grain: One row per jc_dropship_id.
Note: Filters out materials not in dim_product - open biz question: do we care about
      SKU inventory information for SKUs not in mara anymore?
*/

WITH allocation_staging AS (
    SELECT
        {{ dbt_utils.star(from=ref('stg_mif__jc_dropship_control')) }}
    FROM {{ ref('stg_mif__jc_dropship_control') }}
),

dim_product AS (
    SELECT
        product_key,
        material_id
    FROM {{ ref('dim_product') }}
)

SELECT
    -- Surrogate key (fact primary key)
    {{ dbt_utils.generate_surrogate_key(['c.jc_dropship_id']) }} AS inventory_allocation_key,

    -- Dimension foreign keys
    dp.product_key,

    -- Grain / natural keys
    c.jc_dropship_id,
    c.material_id,
    c.dropship_company,
    c.brand,

    -- Measures
    c.dropship_units_assigned,
    c.dropship_units_consumed,

    -- Business event dates
    c.created_date,
    c.created_source,
    c.updated_date,
    c.updated_source,

    -- Audit
    c.last_synced_at

FROM allocation_staging c
LEFT JOIN dim_product dp
    ON c.material_id = dp.material_id
WHERE dp.product_key IS NOT NULL -- filtering out product info not in ECC mara anymore since dim_product is mara based

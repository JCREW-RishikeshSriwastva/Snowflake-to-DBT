WITH t001w AS (
    SELECT
        distribution_channel,
        store_number,
        address_number
    FROM {{ ref("stg_sap__t001w")}}
),

adrc AS (
    SELECT
        address_number,
        region_code
    FROM {{ ref("stg_sap__adrc")}}
),

store_channel_lkp AS (
    -- this CTE explodes out distribution channel into all of its related non-closed store numbers
    -- We use this for the channel level records to make a store record for each channel-material combo
    SELECT 
        distribution_channel,
        store_number
    FROM t001w
    INNER JOIN adrc 
        ON t001w.address_number = adrc.address_number
            AND adrc.region_code <> 'X1'
),

store_level AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['channel_pricing_key', 'store.store_number']) }} AS store_pricing_key, -- need to do this here or unit test doesn't work
        channel_pricing_key,
        sales_organization,
        store.distribution_channel,
        store.store_number,
        material_id,
        material_type,
        condition_type,
        valid_from,
        valid_to,
        amount,
        currency,
        price_type
    FROM {{ ref("promo_pricing_store") }} store
    LEFT JOIN store_channel_lkp lkp
        ON store.store_number = lkp.store_number
        AND store.distribution_channel = lkp.distribution_channel
    WHERE current_date BETWEEN valid_from AND valid_to
        AND lkp.store_number IS NOT NULL -- only open stores, <> region_code 'X1'
),

channel_level AS (
    SELECT
        {{ dbt_utils.star(ref('promo_pricing_channel')) }}
    FROM {{ ref("promo_pricing_channel") }}
    WHERE current_date BETWEEN valid_from AND valid_to
),

explode_channels AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['channel_pricing_key', 'store_number']) }} AS store_pricing_key,
        channel_pricing_key,
        sales_organization,
        ch.distribution_channel,
        lkp.store_number,
        material_id,
        material_type,
        condition_type,
        valid_from,
        valid_to,
        amount,
        currency,
        price_type,
    FROM channel_level ch 
    LEFT JOIN store_channel_lkp lkp
        ON ch.distribution_channel = lkp.distribution_channel
),

combined AS (
    SELECT 
        store_pricing_key,
        channel_pricing_key,
        sales_organization,
        distribution_channel,
        store_number,
        material_id,
        material_type,
        condition_type,
        valid_from,
        valid_to,
        amount,
        currency,
        price_type,
        {{ create_pricing_hierarchy_id() }}
    FROM explode_channels
    UNION ALL
    SELECT
        store_pricing_key,
        channel_pricing_key,
        sales_organization,
        distribution_channel,
        store_number,
        material_id,
        material_type,
        condition_type,
        valid_from,
        valid_to,
        amount,
        currency,
        price_type,
        {{ create_pricing_hierarchy_id() }}    
    FROM store_level
)
 -- union together data from explode channels to store_level. 
 --Do window function over channel_pricing_key. Take row from store_level when duplicate channel_pricing_keys exist
SELECT
    * EXCLUDE hierarchy_id
FROM combined
WHERE LENGTH(material_id) > 5
QUALIFY ROW_NUMBER() OVER (PARTITION BY store_pricing_key ORDER BY hierarchy_id ASC, valid_to DESC, valid_from DESC) = 1
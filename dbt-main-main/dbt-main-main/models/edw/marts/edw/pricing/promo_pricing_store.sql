WITH store_level AS (
    SELECT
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
        price_type
    FROM {{ ref('int_pricing__get_store_records') }}
    WHERE sales_organization = 'S200'
        AND condition_type = 'VKA0'
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['channel_pricing_key', 'store_number']) }} AS store_pricing_key,
    -- note that store_pricing_key is built with the channel_pricing_key, not the individual components throught all related models!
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
    price_type
FROM store_level
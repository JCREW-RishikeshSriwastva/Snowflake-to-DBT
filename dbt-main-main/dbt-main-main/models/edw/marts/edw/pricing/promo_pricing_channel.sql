WITH channel_level AS (
    SELECT 
        channel_pricing_key,
        sales_organization,
        distribution_channel,
        material_id,
        material_type,
        condition_type,
        valid_from,
        valid_to,
        amount,
        currency,
        price_type
    FROM {{ ref('int_pricing__get_channel_records')}}
    WHERE sales_organization = 'S200'
        AND condition_type = 'VKA0'
)

SELECT
    channel_pricing_key,
    sales_organization,
    distribution_channel,
    material_id,
    material_type,
    condition_type,
    valid_from,
    valid_to,
    amount,
    currency,
    price_type
FROM channel_level
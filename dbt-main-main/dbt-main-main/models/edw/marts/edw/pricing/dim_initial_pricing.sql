WITH base AS (
    SELECT
        sales_organization,
        material_id,
        valid_from,
        valid_to,
        amount,
        currency,
        style_material_id,
        is_sku,
        last_synced_at
    FROM {{ ref('int_pricing__prep_initial_prices') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key([
        'material_id',
        'sales_organization',
        'valid_from'
    ]) }} AS initial_price_key,
    {{ dbt_utils.generate_surrogate_key([
        'material_id',
        'sales_organization'
    ]) }} AS initial_price_entity_key,
    material_id,
    sales_organization,
    style_material_id,
    valid_from,
    valid_to,
    amount,
    currency,
    is_sku,
    IFF(
        valid_from <= CURRENT_DATE() AND valid_to >= CURRENT_DATE(),
        TRUE,
        FALSE
    ) AS is_latest_current_price,
    last_synced_at
FROM base

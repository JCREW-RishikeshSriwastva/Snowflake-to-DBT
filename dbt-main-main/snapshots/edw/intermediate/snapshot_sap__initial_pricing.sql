{% snapshot snapshot_sap__initial_pricing %}

{{
    config(
        unique_key='snapshot_key',
        strategy='timestamp',
        updated_at='last_synced_at'
    )
}}

SELECT
    snapshot_key,
    material_id,
    sales_organization,
    condition_number,
    valid_from,
    valid_to,
    amount,
    currency,
    style_material_id,
    is_sku,
    last_synced_at
FROM {{ ref('int_pricing__prep_initial_prices') }}

{% endsnapshot %}

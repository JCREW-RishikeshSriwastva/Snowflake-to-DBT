{{
    config(
        materialized="incremental",
        unique_key="pk",
        incremental_strategy="merge",
        on_schema_change="sync_all_columns",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH inventory_including_attributes AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_prepack_sku_rows')) }}
    FROM
        {{ ref('int_inventory__add_prepack_sku_rows') }}
    {% if is_incremental() %}
    WHERE
        updated_at > (SELECT MAX(updated_at) FROM {{ this }})
{% endif %}
),

in_transit_movements AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_prepack_sku_rows'), 
            except=['pk', 'stock_type', 'storage_location', 'debit_credit_indicator']) }},
        'H' AS stock_type,
        '' AS storage_location,
        CASE
            WHEN movement_type = '101' THEN 'H'
            WHEN movement_type = '102' THEN 'S'
        END AS debit_credit_indicator
    FROM
        inventory_including_attributes
    WHERE
        movement_type IN ('101', '102')
        AND supplying_vendor_id = ''
),

in_transit_movements_including_new_pk AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'client_id', 
            'material_document_id', 
            'material_document_year', 
            'material_line_item_id', 
            'material_id',
            'stock_type']) }} AS pk,
        {{ dbt_utils.star(from=ref('int_inventory__add_prepack_sku_rows'), except=['pk']) }}
    FROM
        in_transit_movements
),

unioned_datasets AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_prepack_sku_rows'), except=['updated_at']) }},
        true AS is_in_transit,
        CURRENT_TIMESTAMP() AS updated_at
    FROM in_transit_movements_including_new_pk
    UNION ALL
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_prepack_sku_rows'), except=['updated_at']) }},
        false AS is_in_transit,
        CURRENT_TIMESTAMP() AS updated_at
    FROM inventory_including_attributes
)

SELECT * FROM unioned_datasets

{{
    config(
        materialized="incremental",
        unique_key="pk",
        incremental_strategy="merge",
        on_schema_change="sync_all_columns",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH mara AS (
    SELECT
        client_id,
        material_id,
        material_category,
        season_code,
        season_year,
        color_code,
        size
    FROM
        {{ ref('stg_sap__mara') }}
    WHERE
        NOT is_deleted
),

mast AS (
    SELECT
        client_id,
        material_id,
        bill_of_material_id
    FROM
        {{ ref('stg_sap__mast') }}
    WHERE
        NOT is_deleted
),

inventory_including_attributes AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_stock_type_attribute')) }}
    FROM
        {{ ref('int_inventory__add_stock_type_attribute') }}
{% if is_incremental() %}
    WHERE
        updated_at > (SELECT MAX(updated_at) FROM {{ this }})
{% endif %}
),

prepack_parents AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_stock_type_attribute')) }}
    FROM
        inventory_including_attributes
    WHERE
        material_category = '11'  -- Prepacks
),

stpo_line_item AS (
    SELECT
        client_id,
        bill_of_material_id,
        component_material_id,
        quantity,
        base_uom
    FROM
        {{ ref('stg_sap__stpo') }}
    WHERE
        NOT is_deleted
),

stpo_add_total_qty AS (
    SELECT
        stpo_line_item.client_id,
        stpo_line_item.bill_of_material_id,
        stpo_line_item.component_material_id,
        stpo_line_item.quantity,
        stpo_line_item.base_uom,
        stpo_sum.total_quantity
    FROM stpo_line_item
    INNER JOIN (
        SELECT
            client_id,
            bill_of_material_id,
            SUM(quantity) AS total_quantity
        FROM
            stpo_line_item
        GROUP BY
            client_id,
            bill_of_material_id
    ) AS stpo_sum
        ON stpo_line_item.client_id = stpo_sum.client_id
            AND stpo_line_item.bill_of_material_id = stpo_sum.bill_of_material_id
),

prepack_skus AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'ppck.client_id', 
            'ppck.material_document_id', 
            'ppck.material_document_year', 
            'ppck.material_line_item_id', 
            'stpo.component_material_id',
            'ppck.stock_type']) }} AS pk,
        ppck.client_id,
        ppck.material_document_id,
        ppck.material_document_year,
        ppck.material_line_item_id,
        stpo.component_material_id AS material_id,
        ppck.stock_type,
        mara.material_category,  -- prepack components are variants
        ppck.style_material_id,
        ppck.generic_material_id,
        ppck.prepack_generic_material_id,
        ppck.material_id AS prepack_material_id,
        mara.season_code,  -- can be different from prepack parent
        mara.season_year,  -- can be different from prepack parent
        ppck.document_posting_date,
        ppck.document_posting_year,
        ppck.document_date,
        ppck.company_code,
        ppck.store_number,
        ppck.distribution_channel,
        ppck.sales_organization,
        ppck.store_category,
        ppck.issuing_material_id,
        ppck.issuing_store_number,
        ppck.issuing_distribution_channel,
        ppck.storage_location,
        ppck.customer_id,
        ppck.business_area,
        ppck.cost_center,
        ppck.profit_center,
        ppck.purchase_document_id,
        ppck.purchase_line_item_id,
        ppck.sales_order_id,
        ppck.sales_line_item_id,
        ppck.gl_account_id,
        ppck.vendor_id,
        ppck.supplying_vendor_id,
        mara.color_code,  -- can be different from prepack parent
        mara.size,  -- can be different from prepack parent
        stpo.base_uom,
        ppck.currency,
        ppck.quantity * stpo.quantity AS quantity,
        (ppck.amount_in_local_currency * stpo.quantity)
            / stpo.total_quantity AS amount_in_local_currency,
        (ppck.delivery_costs_in_local_currency * stpo.quantity)
            / stpo.total_quantity AS delivery_costs_in_local_currency,
        (ppck.value_at_sales_prices_excluding_vat * stpo.quantity)
            / stpo.total_quantity AS value_at_sales_prices_excluding_vat,
        (ppck.value_at_sales_prices_including_vat * stpo.quantity)
            / stpo.total_quantity AS value_at_sales_prices_including_vat,
        ppck.movement_indicator,
        ppck.movement_reason,
        ppck.movement_type,
        ppck.debit_credit_indicator,
        ppck.item_automatically_created,
        ppck.posting_string_for_quantities,
        ppck.special_stock_indicator,
        ppck.is_icx,
        ppck.is_reversal_movement_type,
        ppck.icx_type,
        ppck.created_at,
        ppck.last_synced_at
    FROM prepack_parents AS ppck
    INNER JOIN mast
        ON ppck.client_id = mast.client_id
            AND ppck.material_id = mast.material_id
    INNER JOIN stpo_add_total_qty AS stpo
        ON mast.client_id = stpo.client_id
            AND mast.bill_of_material_id = stpo.bill_of_material_id
    LEFT JOIN mara
        ON ppck.client_id = mara.client_id
            AND stpo.component_material_id = mara.material_id
),

unioned_datasets AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_stock_type_attribute'), except=['updated_at']) }},
        true AS is_prepack_sku,
        CURRENT_TIMESTAMP() AS updated_at
    FROM prepack_skus
    UNION ALL
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_stock_type_attribute'), except=['updated_at']) }},
        false AS is_prepack_sku,
        CURRENT_TIMESTAMP() AS updated_at
    FROM inventory_including_attributes
)

SELECT * FROM unioned_datasets

{{
    config(
        materialized="incremental",
        unique_key="pk",
        incremental_strategy="merge",
        on_schema_change="sync_all_columns",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH inventory_including_core_attributes AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_core_attributes')) }}
    FROM
        {{ ref('int_inventory__add_core_attributes') }}
{% if is_incremental() %}
    WHERE
        last_synced_at > (SELECT MAX(last_synced_at) FROM {{ this }})
{% endif %}
),

t156c AS (
    SELECT
        {{ dbt_utils.star(from=ref('stg_sap__t156c')) }}
    FROM
        {{ ref('stg_sap__t156c') }}
    WHERE
        NOT is_deleted
),

t156m AS (
    SELECT
        {{ dbt_utils.star(from=ref('stg_sap__t156m')) }}
    FROM
        {{ ref('stg_sap__t156m') }}
    WHERE
        NOT is_deleted
),

calculate_stock_type AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_core_attributes'), relation_alias='invt') }},
        CASE
            WHEN t156c.unrestricted_use_stock THEN 'A'
            WHEN t156c.stock_in_quality_inspection THEN 'B'
            WHEN t156c.unrestricted_use_consignment_stock THEN 'A'
            WHEN t156c.quality_inspection_stock_consignment THEN 'B'
            WHEN t156c.blocked_stock_returns THEN 'C'
            WHEN t156c.stock_in_transfer_at_storage_location_level THEN 'F'
            WHEN t156c.stock_in_transfer_at_site_level THEN 'F'
            WHEN t156c.stock_in_transit_1 THEN 'H'
            WHEN t156c.customer_consignment THEN 'K'
            WHEN t156c.returnable_packaging_with_customer THEN 'N'
            WHEN t156c.stock_of_article_provided_by_customer THEN 'G'
            WHEN t156c.sales_order_stock THEN 'A'
            WHEN t156c.stock_of_article_provided_to_vendor THEN 'Q'
            WHEN t156c.consignment_at_customer_in_quality_inspection THEN 'L'
            WHEN t156c.customer_returnable_packaging_in_quality_inspection THEN 'O'
            WHEN t156c.blocked_stock THEN 'D'
            WHEN t156c.blocked_consignment_stock THEN 'D'
            WHEN t156c.sales_order_stock_in_quality_inspection THEN 'B'
            WHEN t156c.blocked_sales_order_stock THEN 'D'
            WHEN t156c.article_provided_to_vendor_in_quality_inspection THEN 'R'
            WHEN t156c.project_stock_unrestricted_use THEN 'A'
            WHEN t156c.project_stock_in_quality_inspection THEN 'B'
            WHEN t156c.project_stock_blocked THEN 'D'
            WHEN t156c.restricted_use_stock THEN 'E'
            WHEN t156c.project_stock_restricted_use THEN 'E'
            WHEN t156c.sales_order_restricted_use_stock THEN 'E'
            WHEN t156c.consignment_at_customer_restricted_use_stock THEN 'M'
            WHEN t156c.returnable_packaging_at_customer_restricted_use_stock THEN 'P'
            WHEN t156c.article_provided_to_vendor_restricted_use_stock THEN 'S'
            WHEN t156c.consignment_restricted_use_stock THEN 'E'
            WHEN t156c.returnable_transport_packaging_unrestricted_use_stock THEN 'A'
            WHEN t156c.returnable_transport_packaging_in_qi THEN 'B'
            WHEN t156c.returnable_transport_packaging_blocked_stock THEN 'D'
            WHEN t156c.returnable_transport_packaging_restricted_use_stock THEN 'E'
            WHEN t156c.tied_empties_stock THEN 'T'
            WHEN t156c.stock_in_transit_2 THEN 'H'
            WHEN t156c.stock_in_transit_3 THEN 'H'
            WHEN t156c.valuated_goods_receipt_blocked_stock THEN 'W'
            WHEN t156c.subcontractor_stock_in_transfer THEN 'U'
            WHEN t156c.customer_consignment_stock_in_transfer THEN 'X'
            WHEN t156c.valuated_goods_receipt_blocked_stock_sales_order THEN 'V'
            WHEN t156c.valuated_goods_receipt_blocked_stock_project THEN 'V'
            WHEN t156c.valuated_goods_receipt_blocked_stock_batch THEN 'V'
            WHEN t156c.valuated_goods_received_blocked_stock_sd_batch THEN 'V'
            WHEN t156c.valuated_goods_receipt_blocked_stock_project_batch THEN 'V'
            ELSE ''
        END AS stock_type
    FROM inventory_including_core_attributes AS invt
    LEFT JOIN t156m
        ON invt.posting_string_for_quantities = t156m.posting_string_for_quantities
            AND invt.stock_type_modification = t156m.stock_type_modification
            AND CASE
                WHEN invt.item_automatically_created = 'X' THEN '02'
                ELSE '01'
            END = t156m.consecutive_counter
    LEFT JOIN t156c
        ON t156m.stock_type_goods_movement_primary = t156c.stock_type_goods_movement_primary
            AND invt.special_stock_indicator = t156c.special_stock_indicator
)

SELECT
    {{ dbt_utils.generate_surrogate_key([
        'client_id', 
        'material_document_id', 
        'material_document_year', 
        'material_line_item_id', 
        'material_id',
        'stock_type']) }} AS pk,
    client_id,
    material_document_id,
    material_document_year,
    material_line_item_id,
    material_id,
    stock_type,
    material_category,
    style_material_id,
    generic_material_id,
    prepack_generic_material_id,
    prepack_material_id,
    season_code,
    season_year,
    document_posting_date,
    document_posting_year,
    document_date,
    company_code,
    store_number,
    distribution_channel,
    sales_organization,
    store_category,
    issuing_material_id,
    issuing_store_number,
    issuing_distribution_channel,
    storage_location,
    customer_id,
    business_area,
    cost_center,
    profit_center,
    purchase_document_id,
    purchase_line_item_id,
    sales_order_id,
    sales_line_item_id,
    gl_account_id,
    vendor_id,
    supplying_vendor_id,
    color_code,
    size,
    base_uom,
    currency,
    quantity,
    amount_in_local_currency,
    delivery_costs_in_local_currency,
    value_at_sales_prices_excluding_vat,
    value_at_sales_prices_including_vat,
    movement_indicator,
    movement_reason,
    movement_type,
    debit_credit_indicator,
    item_automatically_created,
    posting_string_for_quantities,
    special_stock_indicator,
    is_icx,
    is_reversal_movement_type,
    icx_type,
    created_at,
    last_synced_at,
    CURRENT_TIMESTAMP() AS updated_at
FROM
    calculate_stock_type

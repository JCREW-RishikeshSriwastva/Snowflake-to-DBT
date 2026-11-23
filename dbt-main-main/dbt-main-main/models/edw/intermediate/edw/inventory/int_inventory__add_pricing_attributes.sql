{{
    config(
        materialized="incremental",
        unique_key="pk",
        incremental_strategy="merge",
        on_schema_change="sync_all_columns",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH int_pricing__extend_original_prices AS (
    SELECT
        material_id,
        valid_to,
        valid_from,
        amount
    FROM 
        {{ ref('int_pricing__extend_original_prices') }}
    WHERE
        condition_type = 'ZOPR'  -- original price
),

inventory_including_prepacks_and_in_transit AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_in_transit_rows')) }}
    FROM
        {{ ref('int_inventory__add_in_transit_rows') }}
{% if is_incremental() %}
    WHERE
        updated_at > (SELECT MAX(updated_at) FROM {{ this }})
{% endif %}
),

legacy AS (
    SELECT
        pk,
        season_code,
        season_year,
        material_category,
        markdown_status,
        store_number,
        distribution_channel,
        sales_organization,
        prepack_material_id,
        color_code,
        size,
        original_retail_price,
        ticket_price,
        icx_type
    FROM
        {{ ref('stg_edw__t_inventory_movement') }}
),

pricing_channel AS (
    SELECT
        sales_organization,
        distribution_channel,
        material_id,
        valid_from,
        valid_to,
        markdown_status,
        article_status,
        rate
    FROM
        {{ ref('stg_edwprd__fct_prc_chl') }}
    WHERE
        condition_type = 'VKP0'
),

pricing_store AS (
    SELECT
        sales_organization,
        distribution_channel,
        store_number,
        material_id,
        valid_from,
        valid_to,
        markdown_status,
        article_status,
        rate
    FROM
        {{ ref('stg_edwprd__fct_prc_str') }}
    WHERE
        condition_type = 'VKP0'
),

inventory_pricing_attributes AS (
    SELECT
        invt.pk,
        invt.client_id,
        invt.material_document_id,
        invt.material_document_year,
        invt.material_line_item_id,
        invt.material_id,
        invt.stock_type,
        invt.style_material_id,
        invt.generic_material_id,
        invt.prepack_generic_material_id,
        invt.document_posting_date,
        invt.document_posting_year,
        invt.document_date,
    {%- if is_incremental() -%}
        invt.season_code,
        invt.season_year,
        invt.material_category,
        {{ get_markdown_status('\'F\'', 'pricing_store.markdown_status', 'pricing_channel.markdown_status') }} AS markdown_status,
        invt.store_number,
        invt.distribution_channel,
        invt.sales_organization,
        invt.prepack_material_id,
        invt.color_code,
        invt.size,
        COALESCE(eop.amount, 0) AS original_retail_price,
        COALESCE(pricing_store.rate, pricing_channel.rate, 0) AS ticket_price,
        invt.icx_type,
    {%- else -%}
        COALESCE(legacy.season_code, invt.season_code) AS season_code,
        COALESCE(legacy.season_year, invt.season_year) AS season_year,
        COALESCE(legacy.material_category, invt.material_category) AS material_category,
        COALESCE(
            legacy.markdown_status, 
            {{ get_markdown_status('\'F\'', 'pricing_store.markdown_status', 'pricing_channel.markdown_status') }}
        ) AS markdown_status,
        COALESCE(legacy.store_number, invt.store_number) AS store_number,
        COALESCE(legacy.distribution_channel, invt.distribution_channel, '') AS distribution_channel,
        COALESCE(legacy.sales_organization, invt.sales_organization, '') AS sales_organization,
        COALESCE(legacy.prepack_material_id, invt.prepack_material_id, '') AS prepack_material_id,
        COALESCE(legacy.color_code, invt.color_code, '') AS color_code,
        COALESCE(legacy.size, invt.size, '') AS size,
        COALESCE(legacy.original_retail_price, eop.amount, 0) AS original_retail_price,
        COALESCE(legacy.ticket_price, pricing_store.rate, pricing_channel.rate, 0) AS ticket_price,
        COALESCE(legacy.icx_type, invt.icx_type) AS icx_type,
    {%- endif -%}
        invt.store_category,
        invt.issuing_material_id,
        invt.issuing_store_number,
        invt.issuing_distribution_channel,
        COALESCE(pricing_store.article_status, pricing_channel.article_status, '') AS article_status,
        invt.company_code,
        invt.storage_location,
        invt.customer_id,
        invt.business_area,
        invt.cost_center,
        invt.profit_center,
        invt.purchase_document_id,
        invt.purchase_line_item_id,
        invt.sales_order_id,
        invt.sales_line_item_id,
        invt.gl_account_id,
        invt.vendor_id,
        invt.supplying_vendor_id,
        invt.base_uom,
        invt.currency,
        invt.quantity,
        invt.amount_in_local_currency,
        invt.delivery_costs_in_local_currency,
        invt.value_at_sales_prices_excluding_vat,
        invt.value_at_sales_prices_including_vat,
        {{ apply_sign_multiplier('invt', 'quantity') }} AS stock_quantity,
        {{ apply_sign_multiplier('invt', 'amount_in_local_currency') }} AS stock_cost,
        {{ apply_sign_multiplier('invt', 'delivery_costs_in_local_currency') }} AS stock_delivery_costs_in_local_currency,
        {{ apply_sign_multiplier('invt', 'value_at_sales_prices_excluding_vat') }} AS stock_value_at_sales_prices_excluding_vat,
        {{ apply_sign_multiplier('invt', 'value_at_sales_prices_including_vat') }} AS stock_value_at_sales_prices_including_vat,
        COALESCE(
            NULLIFZERO(
                {{ apply_sign_multiplier('invt', 'value_at_sales_prices_excluding_vat') }}
            ),
            eop.amount * {{ apply_sign_multiplier('invt', 'quantity') }}
        ) AS stock_retail_value,
        invt.movement_indicator,
        invt.movement_reason,
        invt.movement_type,
        invt.debit_credit_indicator,
        invt.item_automatically_created,
        invt.posting_string_for_quantities,
        invt.special_stock_indicator,
        invt.is_icx,
        invt.is_reversal_movement_type,
        invt.is_in_transit,
        invt.is_prepack_sku,
        invt.created_at,
        invt.last_synced_at
    FROM inventory_including_prepacks_and_in_transit AS invt
    LEFT JOIN int_pricing__extend_original_prices AS eop
        ON invt.material_id = eop.material_id
            AND invt.document_posting_date BETWEEN eop.valid_from AND eop.valid_to
    LEFT JOIN pricing_channel
        ON invt.sales_organization = pricing_channel.sales_organization
            AND invt.distribution_channel = pricing_channel.distribution_channel
            AND invt.material_id = pricing_channel.material_id
            AND invt.document_posting_date BETWEEN pricing_channel.valid_from AND pricing_channel.valid_to
    LEFT JOIN pricing_store
        ON invt.sales_organization = pricing_store.sales_organization
            AND invt.distribution_channel = pricing_store.distribution_channel
            AND invt.store_number = pricing_store.store_number
            AND invt.material_id = pricing_store.material_id
            AND invt.document_posting_date BETWEEN pricing_store.valid_from AND pricing_store.valid_to
    {% if not is_incremental() %}
        LEFT JOIN legacy
            ON invt.pk = legacy.pk
    {% endif %}
)

SELECT
    pk,
    client_id,
    material_document_id,
    material_document_year,
    material_line_item_id,
    material_id,
    stock_type,
    style_material_id,
    generic_material_id,
    prepack_generic_material_id,
    prepack_material_id,
    document_posting_date,
    document_posting_year,
    document_date,
    season_code,
    season_year,
    material_category,
    markdown_status,
    article_status,
    company_code,
    store_number,
    distribution_channel,
    issuing_material_id,
    issuing_store_number,
    issuing_distribution_channel,
    sales_organization,
    store_category,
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
    original_retail_price,
    ticket_price,
    quantity,
    amount_in_local_currency,
    delivery_costs_in_local_currency,
    value_at_sales_prices_excluding_vat,
    value_at_sales_prices_including_vat,
    stock_quantity,
    stock_cost,
    stock_delivery_costs_in_local_currency,
    stock_retail_value,
    stock_value_at_sales_prices_excluding_vat,
    stock_value_at_sales_prices_including_vat,
    movement_indicator,
    movement_reason,
    movement_type,
    debit_credit_indicator,
    item_automatically_created,
    posting_string_for_quantities,
    special_stock_indicator,
    is_icx,
    is_in_transit,
    is_prepack_sku,
    is_reversal_movement_type,
    icx_type,
    created_at,
    last_synced_at,
    CURRENT_TIMESTAMP() AS updated_at
FROM
    inventory_pricing_attributes

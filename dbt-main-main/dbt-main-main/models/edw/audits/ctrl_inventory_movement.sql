{{
    config(
        enabled = false
    )

}}
--devnote ash_tri: 02/06/2026: if it fails when enabling, start investigating from nulliff functions in stg_sap__mara for fields used as join keys in inventory

{% set old_inventory_movements %}
WITH old_inventory_movements AS (
    SELECT 
        client_id || ':' ||
        material_document_id || ':' ||
        material_document_year || ':' ||
        material_line_item_id || ':' ||
        material_id || ':' ||
        stock_type AS pk,
        generic_material_id,
        prepack_material_id,
        material_category,
        document_posting_date,
        document_date,
        season_code,
        season_year,
        company_code,
        store_number,
        issuing_store_number,
        distribution_channel,        
        sales_organization,
        storage_location,
        vendor_id,
        customer_id,
        business_area,
        cost_center,
        profit_center,
        purchase_document_id,
        purchase_line_item_id,
        sales_order_id,
        sales_line_item_id,
        gl_account_id,
        color_code,
        size,
        stock_type,
        currency,
        base_uom,
        markdown_status,
        movement_indicator,
        movement_reason,
        movement_type,
        debit_credit_indicator,
        special_stock_indicator,
        is_reversal_movement_type,
        quantity,
        original_retail_price,
        ticket_price,
        amount_in_local_currency,
        value_at_sales_prices_excluding_vat,
        all_movements_transfer_amount,
        all_movements_transfer_cost,
        all_movements_transfer_units,
        all_movements_prepack_transfer_cost,
        all_movements_prepack_transfer_units,
        icx_transfer_amount,
        icx_transfer_cost,
        icx_transfer_units,
        icx_prepack_transfer_cost,
        icx_prepack_transfer_units,
        miscellaneous_transfer_amount,
        miscellaneous_transfer_cost,
        miscellaneous_transfer_units,
        miscellaneous_prepack_transfer_cost,
        miscellaneous_prepack_transfer_units,
        net_adjusted_transfer_amount,
        net_adjusted_transfer_cost,
        net_adjusted_transfer_units,
        net_adjusted_prepack_transfer_cost,
        net_adjusted_prepack_transfer_units,
        received_transfer_amount,
        received_transfer_cost,
        received_transfer_units,
        received_prepack_transfer_cost,
        received_prepack_transfer_units
    FROM 
        {{ ref('stg_edw__t_inventory_movement') }}
    WHERE
        document_posting_date >= DATEADD(DAY, -35, CURRENT_DATE)  -- check most recent month
        AND document_posting_date < DATEADD(DAY, -1, CURRENT_DATE)  -- ignore yesterday's postings to avoid sync time false-positives
        AND material_category IN ('02', '11')  -- these are the only material categories the 2 tables have in common
)

SELECT * FROM old_inventory_movements
{% endset %}

{% set new_inventory_movements %}
WITH new_inventory_movements AS (
    SELECT
        client_id || ':' ||
        material_document_id || ':' ||
        material_document_year || ':' ||
        material_line_item_id || ':' ||
        material_id || ':' ||
        stock_type AS pk,
        generic_material_id,
        prepack_material_id,
        material_category,
        document_posting_date,
        document_date,
        season_code,
        season_year,
        company_code,
        store_number,
        issuing_store_number,
        distribution_channel,        
        sales_organization,
        storage_location,
        vendor_id,
        customer_id,
        business_area,
        cost_center,
        profit_center,
        purchase_document_id,
        purchase_line_item_id,
        sales_order_id,
        sales_line_item_id,
        gl_account_id,
        color_code,
        size,
        stock_type,
        currency,
        base_uom,
        markdown_status,
        movement_indicator,
        movement_reason,
        movement_type,
        debit_credit_indicator,
        special_stock_indicator,
        is_reversal_movement_type,
        -- convert the metrics below to how the old movements table (incorrectly) calculates them
        CASE
            WHEN is_reversal_movement_type
                THEN quantity * -1
            ELSE quantity
        END AS quantity,
        original_retail_price,
        ticket_price,
        CASE
            WHEN is_reversal_movement_type
                THEN amount_in_local_currency * -1
            ELSE amount_in_local_currency
        END AS amount_in_local_currency,
        CASE
            WHEN is_reversal_movement_type
                THEN value_at_sales_prices_excluding_vat * -1
            ELSE value_at_sales_prices_excluding_vat
        END AS value_at_sales_prices_excluding_vat,
        all_movements_transfer_amount,
        all_movements_transfer_cost,
        all_movements_transfer_units,
        all_movements_prepack_transfer_cost,
        all_movements_prepack_transfer_units,
        icx_transfer_amount,
        icx_transfer_cost,
        icx_transfer_units,
        icx_prepack_transfer_cost,
        icx_prepack_transfer_units,
        miscellaneous_transfer_amount,
        miscellaneous_transfer_cost,
        miscellaneous_transfer_units,
        miscellaneous_prepack_transfer_cost,
        miscellaneous_prepack_transfer_units,
        net_adjusted_transfer_amount,
        net_adjusted_transfer_cost,
        net_adjusted_transfer_units,
        net_adjusted_prepack_transfer_cost,
        net_adjusted_prepack_transfer_units,
        received_transfer_amount,
        received_transfer_cost,
        received_transfer_units,
        received_prepack_transfer_cost,
        received_prepack_transfer_units
    FROM
        {{ ref('inventory_movement') }}
    WHERE
        document_posting_date >= DATEADD(DAY, -35, CURRENT_DATE)  -- check most recent month
        AND document_posting_date < DATEADD(DAY, -1, CURRENT_DATE)  -- ignore yesterday's postings to avoid sync time false-positives
        AND created_at < CURRENT_DATE  -- ignore today's fresh MSEG data to avoid sync time false-positives
        AND material_category IN ('02', '11')  -- these are the only material categories the 2 tables have in common
)

SELECT * FROM new_inventory_movements
{% endset %}

{{ 
    compare_queries_with_variance(
        a_query = old_inventory_movements,
        b_query = new_inventory_movements,
        primary_key = "PK",
        variance_columns={
            "original_retail_price": 1.5,
            "ticket_price": 1.5,
            "amount_in_local_currency": 1.5,
            "value_at_sales_prices_excluding_vat": 1.5,
            "all_movements_transfer_amount": 1.5,
            "all_movements_transfer_cost": 1.5,
            "all_movements_transfer_units": 1.5,
            "all_movements_prepack_transfer_cost": 1.5,
            "all_movements_prepack_transfer_units": 1.5,
            "icx_transfer_amount": 1.5,
            "icx_transfer_cost": 1.5,
            "icx_transfer_units": 1.5,
            "icx_prepack_transfer_cost": 1.5,
            "icx_prepack_transfer_units": 1.5,
            "miscellaneous_transfer_amount": 1.5,
            "miscellaneous_transfer_cost": 1.5,
            "miscellaneous_transfer_units": 1.5,
            "miscellaneous_prepack_transfer_cost": 1.5,
            "miscellaneous_prepack_transfer_units": 1.5,
            "net_adjusted_transfer_amount": 1.5,
            "net_adjusted_transfer_cost": 1.5,
            "net_adjusted_transfer_units": 1.5,
            "net_adjusted_prepack_transfer_cost": 1.5,
            "net_adjusted_prepack_transfer_units": 1.5,
            "received_transfer_amount": 1.5,
            "received_transfer_cost": 1.5,
            "received_transfer_units": 1.5,
            "received_prepack_transfer_cost": 1.5,
            "received_prepack_transfer_units": 1.5
        }
    ) 
}}

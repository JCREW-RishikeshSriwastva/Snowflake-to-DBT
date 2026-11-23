{{
    config(
        materialized='view',
        enabled = false
    )
}}

/*
    CONTROL REPORT: Compare Legacy vs Refactored Goods Receipt
    
    Purpose:
    - Validates refactored model against legacy EDW table
    - Uses audit_helper.compare_queries to identify discrepancies
    - Helps ensure business logic remains intact after refactoring
    
    Usage:
    - Run: dbt run --select ctrl_goods_receipt
    - Review output for in_a_not_in_b, in_b_not_in_a, count_diff
    - Investigate any mismatches before deploying refactored model
*/

{% set old_goods_receipt %}

    SELECT
        -- Primary key includes calendar_day to match receipt-event grain of new model
        LTRIM(COALESCE(purchase_document_id, ''), '0') || LTRIM(COALESCE(purchase_line_item_id, ''), '0') || COALESCE(material_id, '') || COALESCE(CAST(calendar_day AS VARCHAR), '') as pk,

        -- Normalize all fields for comparison (using column names from staging model)
        COALESCE(company_code, '') as company_code,
        COALESCE(currency_type, '') as currency_type,
        COALESCE(distribution_channel, '') as distribution_channel,
        LTRIM(COALESCE(purchase_document_id, ''), '0') as purchase_document_id,
        COALESCE(document_type, '') as document_type,
        COALESCE(material_id, '') as material_id,
        COALESCE(store_number, '') as store_number,
        COALESCE(purchasing_group, '') as purchasing_group,
        COALESCE(purchasing_org, '') as purchasing_org,
        COALESCE(season_code, '') as season_code,
        COALESCE(sales_organization, '') as sales_organization,
        COALESCE(storage_location, '') as storage_location,
        COALESCE(vendor_id, '') as vendor_id,
        COALESCE(secondary_vendor_id, '') as secondary_vendor_id,
        COALESCE(sourcing_type, '') as sourcing_type,
        COALESCE(incoterms, '') as incoterms,
        COALESCE(commodity_code, '') as commodity_code,
        LTRIM(COALESCE(purchase_line_item_id, ''), '0') as purchase_line_item_id,
        document_date as document_date,
        COALESCE(procurement_type, '') as procurement_type,
        COALESCE(color_code, '') as color_code,
        COALESCE(material_origin_country, '') as material_origin_country,
        in_store_date as in_store_date,
        COALESCE(shipping_instructions, '') as shipping_instructions,
        COALESCE(prepack_material_id, '') as prepack_material_id,
        revised_ship_date as revised_ship_date,
        original_ship_date as original_ship_date,
        COALESCE(size_key, '') as size,
        COALESCE(document_release_indicator, '') as document_release_indicator,
        ROUND(COALESCE(initial_price, 0), 2) as initial_price,
        ROUND(COALESCE(misc_charge_amount, 0), 2) as misc_charge_amount,
        --COALESCE(document_currency, '') as document_currency,
        ROUND(COALESCE(duty_amount, 0), 2) as duty_amount,
        ROUND(COALESCE(commission_amount, 0), 2) as commission_amount,
        ROUND(COALESCE(broker_fee_amount, 0), 2) as broker_fee_amount,
        ROUND(COALESCE(freight_amount, 0), 2) as freight_amount,
        ROUND(COALESCE(misc_charge_percent, 0), 2) as misc_charge_percent,
        ROUND(COALESCE(duty_percent, 0), 2) as duty_percent,
        ROUND(COALESCE(commission_percent, 0), 2) as commission_percent,
        ROUND(COALESCE(broker_fee_percent, 0), 2) as broker_fee_percent,
        ROUND(COALESCE(received_quantity, 0), 2) as received_quantity,
        ROUND(COALESCE(goods_receipt_amount, 0), 2) as goods_receipt_amount,
        ROUND(COALESCE(goods_receipt_landed_cost, 0), 2) as goods_receipt_landed_cost,
        ROUND(COALESCE(received_quantity_prepack, 0), 2) as received_quantity_prepack,
        COALESCE(base_uom, '') as base_uom,
        COALESCE(local_currency, '') as local_currency,
        calendar_day as calendar_day,
        COALESCE(item_shipping_method, '') as item_shipping_method,

    FROM {{ ref('stg_edw__t_po_goods_receipt') }}
    WHERE document_date >= '2023-01-30'
{% endset %}

{% set new_goods_receipt %}

    SELECT
        -- Primary key includes document_posting_date (alias matches legacy calendar_day) to match receipt-event grain of new model
        LTRIM(COALESCE(purchase_document_id, ''), '0') || LTRIM(COALESCE(purchase_line_item_id, ''), '0') || COALESCE(material_id, '') || COALESCE(CAST(document_posting_date AS VARCHAR), '') as pk,

        -- All fields from new model (already normalized in staging/enriched models)
        COALESCE(company_code, '') as company_code,
        COALESCE(currency_type, '') as currency_type,
        COALESCE(distribution_channel, '') as distribution_channel,
        LTRIM(COALESCE(purchase_document_id, ''), '0') as purchase_document_id,
        COALESCE(document_type, '') as document_type,
        COALESCE(material_id, '') as material_id,
        COALESCE(store_number, '') as store_number,
        COALESCE(purchasing_group, '') as purchasing_group,
        COALESCE(purchasing_org, '') as purchasing_org,
        COALESCE(season_code, '') as season_code,
        COALESCE(sales_organization, '') as sales_organization,
        COALESCE(storage_location, '') as storage_location,
        COALESCE(vendor_id, '') as vendor_id,
        COALESCE(secondary_vendor_id, '') as secondary_vendor_id,
        COALESCE(sourcing_type, '') as sourcing_type,
        COALESCE(incoterms, '') as incoterms,
        COALESCE(commodity_code, '') as commodity_code,
        LTRIM(COALESCE(purchase_line_item_id, ''), '0') as purchase_line_item_id,
        document_date as document_date,
        COALESCE(procurement_type, '') as procurement_type,
        COALESCE(color_code, '') as color_code,
        COALESCE(material_origin_country, '') as material_origin_country,
        in_store_date as in_store_date,
        COALESCE(shipping_instructions, '') as shipping_instructions,
        COALESCE(prepack_material_id, '') as prepack_material_id,
        revised_ship_date as revised_ship_date,
        original_ship_date as original_ship_date,
        COALESCE(size, '') as size,
        COALESCE(document_release_indicator, '') as document_release_indicator,
        ROUND(COALESCE(initial_price, 0), 2) as initial_price,
        ROUND(COALESCE(misc_charge_amount, 0), 2) as misc_charge_amount,
        --COALESCE(document_currency, '') as document_currency,
        ROUND(COALESCE(duty_amount, 0), 2) as duty_amount,
        ROUND(COALESCE(commission_amount, 0), 2) as commission_amount,
        ROUND(COALESCE(broker_fee_amount, 0), 2) as broker_fee_amount,
        ROUND(COALESCE(freight_amount, 0), 2) as freight_amount,
        ROUND(COALESCE(misc_charge_percent, 0), 2) as misc_charge_percent,
        ROUND(COALESCE(duty_percent, 0), 2) as duty_percent,
        ROUND(COALESCE(commission_percent, 0), 2) as commission_percent,
        ROUND(COALESCE(broker_fee_percent, 0), 2) as broker_fee_percent,
        ROUND(COALESCE(received_quantity, 0), 2) as received_quantity,
        ROUND(COALESCE(goods_receipt_amount, 0), 2) as goods_receipt_amount,
        ROUND(COALESCE(goods_receipt_landed_cost, 0), 2) as goods_receipt_landed_cost,
        ROUND(COALESCE(received_quantity_prepack, 0), 2) as received_quantity_prepack,
        COALESCE(base_uom, '') as base_uom,
        COALESCE(local_currency, '') as local_currency,
        document_posting_date as calendar_day,
        COALESCE(item_shipping_method, '') as item_shipping_method,

    FROM (
        SELECT * FROM {{ ref('goods_receipt_sku') }} WHERE NOT is_legacy_data
        UNION ALL
        SELECT * FROM {{ ref('goods_receipt_prepack') }} WHERE NOT is_legacy_data
    )  combined

{% endset %}

{{ 
    audit_helper.compare_queries(
        a_query=old_goods_receipt,
        b_query=new_goods_receipt,
        primary_key = "pk",
        summarize = true
    )
}}
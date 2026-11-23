{{
    config(
        materialized="view"
    )
}}

WITH icx_types AS (
    SELECT *
    FROM {{ ref('icx_types') }}
),

mara AS (
    SELECT
        client_id,
        material_id,
        material_category,
        season_code,
        season_year,
        style_material_id,
        parent_material_id,
        prepack_generic_material_id,
        color_code,
        size
    FROM
        {{ ref('stg_sap__mara') }}
    WHERE
        NOT is_deleted
),

mkpf AS (
    SELECT
        client_id,
        material_document_id,
        material_document_year,
        document_date
    FROM
        {{ ref('stg_sap__mkpf') }}
    WHERE
        NOT is_deleted
),

mseg AS (
    SELECT
        client_id,
        material_document_id,
        material_document_year,
        material_line_item_id,
        material_id,
        issuing_material_id,
        document_posting_date,
        document_posting_year,
        company_code,
        store_number,
        issuing_store_number,
        storage_location,
        vendor_id,
        supplying_vendor_id,
        customer_id,
        business_area,
        cost_center,
        profit_center,
        purchase_document_id,
        purchase_line_item_id,
        sales_order_id,
        sales_line_item_id,
        gl_account_id,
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
        stock_type_modification,
        created_at,
        last_synced_at
    FROM 
        {{ ref('stg_sap__mseg') }} AS mseg
    WHERE
        material_document_year >= {{ var('inventory_start_year') }}
        AND NOT is_deleted
),

t001w AS (
    SELECT
        store_number,
        distribution_channel,
        sales_org,
        store_category
    FROM
        {{ ref('stg_sap__t001w') }}
),

t156 AS (
    SELECT
        client_id,
        movement_type,
        is_reversal_movement_type
    FROM
        {{ ref('stg_sap__t156') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key([
        'mseg.client_id', 
        'mseg.material_document_id', 
        'mseg.material_document_year', 
        'mseg.material_line_item_id', 
        'mseg.material_id']) }} AS pk,
    mseg.client_id,
    mseg.material_document_id,
    mseg.material_document_year,
    mseg.material_line_item_id,
    mseg.material_id,
    mseg.issuing_material_id,
    COALESCE(mara.material_category, '') AS material_category,
    COALESCE(mara.style_material_id, '') AS style_material_id,
    COALESCE(
        NULLIF(mara.parent_material_id, ''),
        NULLIF(mara.prepack_generic_material_id, ''),
        NULLIF(mara.style_material_id, ''),
        ''  -- the result for old-style 5-character material ids - this is very rare
    ) AS generic_material_id,  -- we need to always have a generic defined for reporting
    COALESCE(mara.prepack_generic_material_id, '') AS prepack_generic_material_id,
    CASE 
        WHEN COALESCE(mara.material_category, '') = '11'
        THEN mseg.material_id
        ELSE ''  -- placeholder: will be populated in prepack model for prepack skus
    END AS prepack_material_id,
    COALESCE(mara.season_code, '') AS season_code,
    COALESCE(mara.season_year, 0) AS season_year,
    mseg.document_posting_date,
    mseg.document_posting_year,
    mkpf.document_date,
    mseg.company_code,
    mseg.store_number,
    COALESCE(ship_to.distribution_channel, '') AS distribution_channel,
    COALESCE(ship_to.sales_org, '') AS sales_organization,
    COALESCE(ship_to.store_category, '') AS store_category,
    mseg.issuing_store_number,
    COALESCE(ship_from.distribution_channel, '') AS issuing_distribution_channel,
    mseg.storage_location,
    mseg.customer_id,
    mseg.business_area,
    mseg.cost_center,
    mseg.profit_center,
    mseg.purchase_document_id,
    mseg.purchase_line_item_id,
    mseg.sales_order_id,
    mseg.sales_line_item_id,
    mseg.gl_account_id,
    mseg.vendor_id,
    mseg.supplying_vendor_id,
    COALESCE(mara.color_code, '') AS color_code,
    COALESCE(mara.size, '') AS size,
    mseg.base_uom,
    mseg.currency,
    mseg.quantity,
    mseg.amount_in_local_currency,
    mseg.delivery_costs_in_local_currency,
    mseg.value_at_sales_prices_excluding_vat,
    mseg.value_at_sales_prices_including_vat,
    mseg.movement_indicator,
    mseg.movement_reason,
    mseg.movement_type,
    mseg.debit_credit_indicator,
    mseg.item_automatically_created,
    mseg.posting_string_for_quantities,
    mseg.special_stock_indicator,
    mseg.stock_type_modification,
    COALESCE(
        mseg.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
        AND ship_from.distribution_channel != ship_to.distribution_channel, FALSE
    ) AS is_icx,
    COALESCE(t156.is_reversal_movement_type, FALSE) AS is_reversal_movement_type,
    CASE
        WHEN icx_types.icx_type = 'C' THEN 
            -- This code is to distinguish 301/302/351/352 Ds from Cs - we reclassify them generically as Os
            CASE
                WHEN mseg.movement_type IN ('301', '351')
                    AND ((TRY_TO_NUMBER(mseg.store_number) IS NOT NULL AND mseg.debit_credit_indicator = 'H') OR
                         (TRY_TO_NUMBER(mseg.store_number) IS NULL AND mseg.debit_credit_indicator = 'S'))
                THEN 'O'  
                WHEN mseg.movement_type IN ('302', '352')
                    AND ((TRY_TO_NUMBER(mseg.store_number) IS NOT NULL AND mseg.debit_credit_indicator = 'S') OR
                         (TRY_TO_NUMBER(mseg.store_number) IS NULL AND mseg.debit_credit_indicator = 'H'))
                THEN 'O'  
                ELSE icx_types.icx_type
            END
        WHEN mseg.movement_type IN ('101', '102', '105', '106') AND mseg.vendor_id != ''
            THEN 'A'
        WHEN mseg.movement_type IN ('122', '123') AND mseg.vendor_id != ''
            THEN 'B'
        WHEN mseg.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
            THEN 'O' -- in this context 'O' means 'other' - a new ICX code to signify something other than 'Z'
        ELSE 'Z'
    END AS icx_type,
    mseg.created_at,
    mseg.last_synced_at
FROM mseg
LEFT JOIN mara
    ON mseg.client_id = mara.client_id
        AND mseg.material_id = mara.material_id
LEFT JOIN mkpf
    ON mseg.client_id = mkpf.client_id
        AND mseg.material_document_id = mkpf.material_document_id
        AND mseg.material_document_year = mkpf.material_document_year
LEFT JOIN t156
    ON mseg.client_id = t156.client_id
        AND mseg.movement_type = t156.movement_type
LEFT JOIN t001w AS ship_to
    ON mseg.store_number = ship_to.store_number
LEFT JOIN t001w AS ship_from
    ON mseg.issuing_store_number = ship_from.store_number
LEFT JOIN icx_types
    ON CONCAT(ship_to.distribution_channel, ship_to.store_category) = icx_types.zwerks
        AND CONCAT(ship_from.distribution_channel, ship_from.store_category) = icx_types.zumwrk

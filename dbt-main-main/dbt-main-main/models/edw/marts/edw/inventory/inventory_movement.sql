{{
    config(
        materialized="incremental",
        unique_key="pk",
        incremental_strategy="merge",
        on_schema_change="sync_all_columns",
        snowflake_warehouse="DBT_DEV_M_WH" if target.name == "dev" else "DBT_M_WH"
    )
}}

WITH inventory_attributes AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_pricing_attributes')) }}
    FROM {{ ref('int_inventory__add_pricing_attributes') }}
{% if is_incremental() %}
    WHERE
        updated_at > (SELECT MAX(updated_at) FROM {{ this }})
{% endif %}
),

tmca AS (
    SELECT
        client_id,
        movement_type,
        special_stock_indicator,
        movement_indicator,
        is_inventory_correction,
        is_physical_inventory,
        is_return,
        is_stock_transfer
    FROM
        {{ ref('stg_sap__tmca') }}
),

inventory_movement AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_pricing_attributes'), relation_alias='attr') }},
        tmca.is_inventory_correction,
        tmca.is_physical_inventory,
        tmca.is_return,
        tmca.is_stock_transfer,
        CASE
            WHEN attr.material_category = '02'
                THEN
                    CASE
                        WHEN attr.stock_value_at_sales_prices_including_vat = 0 
                            AND attr.prepack_material_id = '' THEN
                            attr.stock_value_at_sales_prices_including_vat
                        ELSE
                            COALESCE(
                                NULLIFZERO(attr.stock_value_at_sales_prices_including_vat),
                                attr.original_retail_price * attr.stock_quantity
                            )
                    END
            ELSE 0
        END AS all_movements_transfer_amount,
        CASE
            WHEN attr.material_category = '02'
                THEN attr.stock_cost
            ELSE 0
        END AS all_movements_transfer_cost,
        CASE
            WHEN attr.material_category = '02'
                THEN attr.stock_quantity
            ELSE 0
        END AS all_movements_transfer_units,
        CASE
            WHEN attr.material_category = '11'
                THEN attr.stock_cost
            ELSE 0
        END AS all_movements_prepack_transfer_cost,
        CASE
            WHEN attr.material_category = '11'
                THEN attr.stock_quantity
            ELSE 0
        END AS all_movements_prepack_transfer_units,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND attr.is_icx
                            THEN
                                CASE
                                    WHEN attr.stock_value_at_sales_prices_including_vat = 0 
                                        AND attr.prepack_material_id = '' THEN
                                        attr.stock_value_at_sales_prices_including_vat
                                    ELSE
                                        COALESCE(
                                            NULLIFZERO(attr.stock_value_at_sales_prices_including_vat),
                                            attr.original_retail_price * attr.stock_quantity
                                        )
                                END
                        ELSE 0
                    END
            ELSE 0
        END AS icx_transfer_amount,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND attr.is_icx
                            THEN attr.stock_cost
                        ELSE 0
                    END
            ELSE 0
        END AS icx_transfer_cost,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND attr.is_icx
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            ELSE 0
        END AS icx_transfer_units,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND attr.is_icx
                            THEN attr.stock_cost
                        ELSE 0
                    END
            ELSE 0
        END AS icx_prepack_transfer_cost,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND attr.is_icx
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            ELSE 0
        END AS icx_prepack_transfer_units,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND attr.icx_type NOT IN ('C', 'Z')
                            THEN
                                CASE
                                    WHEN attr.stock_value_at_sales_prices_including_vat = 0 
                                        AND attr.prepack_material_id = '' THEN
                                        attr.stock_value_at_sales_prices_including_vat
                                    ELSE
                                        COALESCE(
                                            NULLIFZERO(attr.stock_value_at_sales_prices_excluding_vat),
                                            attr.original_retail_price * attr.stock_quantity
                                        )
                                END
                        ELSE 0
                    END
            ELSE 0
        END AS miscellaneous_transfer_amount,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND attr.icx_type NOT IN ('C', 'Z')
                            THEN attr.stock_cost
                        ELSE 0
                    END
            ELSE 0
        END AS miscellaneous_transfer_cost,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND attr.icx_type NOT IN ('C', 'Z')
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            ELSE 0
        END AS miscellaneous_transfer_units,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND NOT attr.is_icx AND attr.icx_type NOT IN ('C', 'Z')
                            THEN attr.stock_cost
                        ELSE 0
                    END
            ELSE 0
        END AS miscellaneous_prepack_transfer_cost,
        CASE
            WHEN attr.movement_type IN ('301', '302', '351', '352', '641', '643', '644')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND NOT attr.is_icx AND attr.icx_type NOT IN ('C', 'Z')
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            ELSE 0
        END AS miscellaneous_prepack_transfer_units,
        CASE
            WHEN attr.movement_type IN ('291', '292', '701', '702', '888', '889', '991', '992')
                OR (SUBSTR(attr.movement_type, 1, 1) = 'Z' AND SUBSTR(attr.movement_type, 2, 2) BETWEEN '01' AND '42')
                THEN
                    CASE
                        WHEN attr.material_category = '02'
                            THEN
                                CASE
                                    WHEN attr.stock_value_at_sales_prices_including_vat = 0 
                                        AND attr.prepack_material_id = '' THEN
                                        attr.stock_value_at_sales_prices_including_vat
                                    ELSE
                                        COALESCE(
                                            NULLIFZERO(attr.stock_value_at_sales_prices_including_vat),
                                            attr.original_retail_price * attr.stock_quantity
                                        )
                                END
                        ELSE 0
                    END
            ELSE 0
        END AS net_adjusted_transfer_amount,
        CASE
            WHEN attr.movement_type IN ('291', '292', '701', '702', '888', '889', '991', '992')
                OR (SUBSTR(attr.movement_type, 1, 1) = 'Z' AND SUBSTR(attr.movement_type, 2, 2) BETWEEN '01' AND '42')
                THEN
                    CASE
                        WHEN attr.material_category = '02'
                            THEN attr.stock_cost
                        ELSE 0
                    END
            ELSE 0
        END AS net_adjusted_transfer_cost,
        CASE
            WHEN attr.movement_type IN ('291', '292', '701', '702', '888', '889', '991', '992')
                OR (SUBSTR(attr.movement_type, 1, 1) = 'Z' AND SUBSTR(attr.movement_type, 2, 2) BETWEEN '01' AND '42')
                THEN
                    CASE
                        WHEN attr.material_category = '02'
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            ELSE 0
        END AS net_adjusted_transfer_units,
        CASE
            WHEN attr.movement_type IN ('291', '292', '701', '702', '888', '889', '991', '992')
                OR (SUBSTR(attr.movement_type, 1, 1) = 'Z' AND SUBSTR(attr.movement_type, 2, 2) BETWEEN '01' AND '42')
                THEN
                    CASE
                        WHEN attr.material_category = '11'
                            THEN attr.stock_cost
                        ELSE 0
                    END
            ELSE 0
        END AS net_adjusted_prepack_transfer_cost,
        CASE
            WHEN attr.movement_type IN ('291', '292', '701', '702', '888', '889', '991', '992')
                OR (SUBSTR(attr.movement_type, 1, 1) = 'Z' AND SUBSTR(attr.movement_type, 2, 2) BETWEEN '01' AND '42')
                THEN
                    CASE
                        WHEN attr.material_category = '11'
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            ELSE 0
        END AS net_adjusted_prepack_transfer_units,
        CASE
            WHEN attr.movement_type IN ('101', '102', '105', '106', '122', '123', '320')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND icx_type != 'Z'
                            THEN
                                CASE
                                    WHEN attr.stock_value_at_sales_prices_including_vat = 0 
                                     AND attr.prepack_material_id = '' THEN
                                        attr.stock_value_at_sales_prices_including_vat
                                    ELSE
                                        COALESCE(
                                            NULLIFZERO(attr.stock_value_at_sales_prices_including_vat),
                                            attr.original_retail_price * attr.stock_quantity
                                       )
                                END
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('301', '302', '351', '352')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND icx_type IN ('C', 'X')
                            THEN
                                CASE
                                    WHEN attr.stock_value_at_sales_prices_including_vat = 0 
                                     AND attr.prepack_material_id = '' THEN
                                        attr.stock_value_at_sales_prices_including_vat
                                    ELSE
                                        COALESCE(
                                            NULLIFZERO(attr.stock_value_at_sales_prices_including_vat), 
                                            attr.original_retail_price * attr.stock_quantity
                                        )
                                END
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('319')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx
                            THEN 
                                CASE
                                    WHEN attr.stock_value_at_sales_prices_including_vat = 0 
                                     AND attr.prepack_material_id = '' THEN
                                        attr.stock_value_at_sales_prices_including_vat
                                    ELSE
                                        COALESCE(
                                            NULLIFZERO(attr.stock_value_at_sales_prices_including_vat), 
                                            attr.original_retail_price * attr.stock_quantity
                                        )
                                END
                        ELSE 0
                    END
            ELSE 0
        END AS received_transfer_amount,
        CASE
            WHEN attr.movement_type IN ('101', '102', '105', '106', '122', '123', '320')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND icx_type != 'Z'
                            THEN attr.stock_cost
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('301', '302', '351', '352')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND icx_type IN ('C', 'X')
                            THEN attr.stock_cost
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('319')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx
                            THEN attr.stock_cost
                        ELSE 0
                    END
            ELSE 0
        END AS received_transfer_cost,
        CASE
            WHEN attr.movement_type IN ('101', '102', '105', '106', '122', '123', '320')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND icx_type != 'Z'
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('301', '302', '351', '352')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx AND attr.icx_type IN ('C', 'X')
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('319')
                THEN
                    CASE
                        WHEN attr.material_category = '02' AND NOT attr.is_icx
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            ELSE 0
        END AS received_transfer_units,
        CASE
            WHEN attr.movement_type IN ('101', '102', '105', '106', '122', '123', '320')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND NOT attr.is_icx AND icx_type != 'Z'
                            THEN attr.stock_cost
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('301', '302', '351', '352')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND NOT attr.is_icx AND icx_type IN ('C', 'X')
                            THEN attr.stock_cost
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('319')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND NOT attr.is_icx
                            THEN attr.stock_cost
                        ELSE 0
                    END
            ELSE 0
        END AS received_prepack_transfer_cost,
        CASE
            WHEN attr.movement_type IN ('101', '102', '105', '106', '122', '123', '320')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND NOT attr.is_icx AND icx_type != 'Z'
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('301', '302', '351', '352')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND NOT attr.is_icx AND icx_type IN ('C', 'X')
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            WHEN attr.movement_type IN ('319')
                THEN
                    CASE
                        WHEN attr.material_category = '11' AND NOT attr.is_icx
                            THEN attr.stock_quantity
                        ELSE 0
                    END
            ELSE 0
        END AS received_prepack_transfer_units
    FROM inventory_attributes AS attr
    LEFT JOIN tmca
        ON attr.client_id = tmca.client_id
            AND attr.movement_type = tmca.movement_type
            AND attr.special_stock_indicator = tmca.special_stock_indicator
            AND attr.movement_indicator = tmca.movement_indicator
)

SELECT
    pk,
    client_id,
    material_document_id,
    material_document_year,
    material_line_item_id,
    material_id,
    stock_type,
    generic_material_id,
    prepack_material_id,
    document_posting_date,
    document_posting_year,
    document_date,
    season_code,
    season_year,
    company_code,
    store_number,
    distribution_channel,
    issuing_material_id,
    issuing_store_number,
    issuing_distribution_channel,
    sales_organization,
    store_category,
    markdown_status,
    storage_location,
    vendor_id,
    color_code,
    size,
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
    ROUND(quantity) AS quantity,
    ROUND(original_retail_price, 2) AS original_retail_price,
    ROUND(ticket_price, 2) AS ticket_price,
    ROUND(amount_in_local_currency, 2) AS amount_in_local_currency,
    ROUND(delivery_costs_in_local_currency, 2) AS delivery_costs_in_local_currency,
    ROUND(value_at_sales_prices_excluding_vat, 2) AS value_at_sales_prices_excluding_vat,
    ROUND(value_at_sales_prices_including_vat, 2) AS value_at_sales_prices_including_vat,
    ROUND(stock_quantity, 2) AS stock_quantity,
    ROUND(stock_cost, 2) AS stock_cost,
    ROUND(stock_retail_value, 2) AS stock_retail_value,
    ROUND(stock_delivery_costs_in_local_currency, 2) AS stock_delivery_costs_in_local_currency,
    ROUND(stock_value_at_sales_prices_excluding_vat, 2) AS stock_value_at_sales_prices_excluding_vat,
    ROUND(stock_value_at_sales_prices_including_vat, 2) AS stock_value_at_sales_prices_including_vat,
    ROUND(all_movements_transfer_amount, 2) AS all_movements_transfer_amount,
    ROUND(all_movements_transfer_cost, 2) AS all_movements_transfer_cost,
    ROUND(all_movements_transfer_units) AS all_movements_transfer_units,
    ROUND(all_movements_prepack_transfer_cost, 2) AS all_movements_prepack_transfer_cost,
    ROUND(all_movements_prepack_transfer_units) AS all_movements_prepack_transfer_units,
    ROUND(icx_transfer_amount, 2) AS icx_transfer_amount,
    ROUND(icx_transfer_cost, 2) AS icx_transfer_cost,
    ROUND(icx_transfer_units) AS icx_transfer_units,
    ROUND(icx_prepack_transfer_cost, 2) AS icx_prepack_transfer_cost,
    ROUND(icx_prepack_transfer_units) AS icx_prepack_transfer_units,
    ROUND(miscellaneous_transfer_amount, 2) AS miscellaneous_transfer_amount,
    ROUND(miscellaneous_transfer_cost, 2) AS miscellaneous_transfer_cost,
    ROUND(miscellaneous_transfer_units) AS miscellaneous_transfer_units,
    ROUND(miscellaneous_prepack_transfer_cost, 2) AS miscellaneous_prepack_transfer_cost,
    ROUND(miscellaneous_prepack_transfer_units) AS miscellaneous_prepack_transfer_units,
    ROUND(net_adjusted_transfer_amount, 2) AS net_adjusted_transfer_amount,
    ROUND(net_adjusted_transfer_cost, 2) AS net_adjusted_transfer_cost,
    ROUND(net_adjusted_transfer_units) AS net_adjusted_transfer_units,
    ROUND(net_adjusted_prepack_transfer_cost, 2) AS net_adjusted_prepack_transfer_cost,
    ROUND(net_adjusted_prepack_transfer_units) AS net_adjusted_prepack_transfer_units,
    ROUND(received_transfer_amount, 2) AS received_transfer_amount,
    ROUND(received_transfer_cost, 2) AS received_transfer_cost,
    ROUND(received_transfer_units) AS received_transfer_units,
    ROUND(received_prepack_transfer_cost, 2) AS received_prepack_transfer_cost,
    ROUND(received_prepack_transfer_units) AS received_prepack_transfer_units,
    item_automatically_created,
    posting_string_for_quantities,
    material_category,
    movement_indicator,
    movement_reason,
    movement_type,
    debit_credit_indicator,
    special_stock_indicator,
    is_icx,
    is_in_transit,
    is_prepack_sku,
    is_reversal_movement_type,
    is_inventory_correction,
    is_physical_inventory,
    is_return,
    is_stock_transfer,
    icx_type,
    created_at,
    last_synced_at,
    CURRENT_TIMESTAMP() AS updated_at
FROM inventory_movement

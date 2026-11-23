{{ config(
    materialized='table'
) }}

/*
    Purpose: Prepares the mixed grain base table for all open PO lines - Generic, Prepack Parent and prepack children

    Business Rules:
    - Only includes OPEN orders (calculated_remaining_quantity > 0 AND delivery_indicator = FALSE)
    - Reads from base_enriched and calculates remaining-quantity dollar amounts inline
    - Prepack parents show aggregated children metrics
    - Generic and exploded children show line-level metrics
    - is_prepack_parent flag can be used to exclude prepack parent rows and only look at sku level rows for aggregation.

    Row Type Amount Logic:
    - GENERIC rows: Calculate costs from net_price * calculated_remaining_quantity
    - PARENT rows: Zero amounts (aggregated from children via children_totals CTE)
    - CHILD rows: Prorate parent costs based on component proportion

    Output Grain: One row per purchase_document_id + purchase_line_item_id + material_id + row_type

    Downstream: open_purchase_orders_sku (SKU grain), open_purchase_orders_prepack (prepack grain)
*/

WITH base_enriched AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_purchase_order__base_enriched')) }}
    FROM {{ ref('int_purchase_order__base_enriched') }}
    WHERE calculated_remaining_quantity > 0
        AND delivery_indicator = FALSE
),

conditions AS (
    SELECT
        document_condition_number,
        condition_item_number,
        misc_charge_percent,
        duty_percent,
        commission_percent,
        broker_fee_percent,
        freight_rate
    FROM {{ ref('int_purchase_order__pivot_pricing_conditions') }}
),

-- Calculate parent-level costs for proration to children
-- NOTE: Joins to conditions table directly to get raw rates (PARENT rows have rates=0 in base_enriched)
prepack_parent_costs AS (
    SELECT
        b.purchase_document_id,
        b.purchase_line_item_id,
        b.material_id as parent_material_id,
        b.calculated_remaining_quantity as parent_remaining_quantity,
        b.net_price as parent_net_price,

        -- Parent's total FOB cost
        (b.calculated_remaining_quantity * b.net_price) as parent_fob_cost,

        -- Parent condition amounts (UNROUNDED - will be prorated to children)
        /* Reason for division by 1000:
            SAP stores the percentage rate in table.column - konv.kbetr in the scale of 1000.
            So when using it for calculation, legacy BW table divides it by 1000
            instead of 100 that we normally do for percentages.
        */

        b.net_price * COALESCE(cond.misc_charge_percent, 0) * b.calculated_remaining_quantity / 1000 as parent_misc_charge_amount,
        b.net_price * COALESCE(cond.duty_percent, 0) * b.calculated_remaining_quantity / 1000 as parent_duty_amount,
        b.net_price * COALESCE(cond.commission_percent, 0) * b.calculated_remaining_quantity / 1000 as parent_commission_amount,
        b.net_price * COALESCE(cond.broker_fee_percent, 0) * b.calculated_remaining_quantity / 1000 as parent_broker_fee_amount,
        COALESCE(cond.freight_rate, 0) * b.calculated_remaining_quantity as parent_freight_amount

    FROM base_enriched b
    LEFT JOIN conditions cond
        ON TRY_TO_NUMBER(b.document_condition_number) = cond.document_condition_number
        AND TRY_TO_NUMBER(b.purchase_line_item_id) = cond.condition_item_number
    WHERE b.row_type = 'PARENT'
),

-- Enriched base with remaining-quantity dollar amounts
with_amounts AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_purchase_order__base_enriched'), relation_alias='b', except=['net_price']) }},

        -- NET PRICE (prorated for CHILD rows using remaining quantity)
        CASE
            WHEN b.row_type = 'CHILD' THEN
                -- Prorate parent's total FOB cost and divide by child quantity to get per-unit price
                ROUND(
                    COALESCE(parent_costs.parent_fob_cost, 0) *
                    b.component_quantity / NULLIF(b.prepack_total_quantity, 0) /
                    NULLIF(b.calculated_remaining_quantity, 0),
                    2
                )
            ELSE b.net_price
        END as net_price,

        -- CONDITION AMOUNTS ($) using calculated_remaining_quantity
        CASE
            WHEN b.row_type = 'PARENT' THEN 0
            WHEN b.row_type = 'CHILD' THEN
                ROUND(
                    COALESCE(parent_costs.parent_misc_charge_amount, 0) *
                    b.component_quantity / NULLIF(b.prepack_total_quantity, 0),
                2)
            ELSE ROUND(b.net_price * b.misc_charge_percent * b.calculated_remaining_quantity / 1000, 2)
        END as misc_charge_amount,

        CASE
            WHEN b.row_type = 'PARENT' THEN 0
            WHEN b.row_type = 'CHILD' THEN
                ROUND(
                    COALESCE(parent_costs.parent_duty_amount, 0) *
                    b.component_quantity / NULLIF(b.prepack_total_quantity, 0),
                2)
            ELSE ROUND(b.net_price * b.duty_percent * b.calculated_remaining_quantity / 1000, 2)
        END as duty_amount,

        CASE
            WHEN b.row_type = 'PARENT' THEN 0
            WHEN b.row_type = 'CHILD' THEN
                ROUND(
                    COALESCE(parent_costs.parent_commission_amount, 0) *
                    b.component_quantity / NULLIF(b.prepack_total_quantity, 0),
                2)
            ELSE ROUND(b.net_price * b.commission_percent * b.calculated_remaining_quantity / 1000, 2)
        END as commission_amount,

        CASE
            WHEN b.row_type = 'PARENT' THEN 0
            WHEN b.row_type = 'CHILD' THEN
                ROUND(
                    COALESCE(parent_costs.parent_broker_fee_amount, 0) *
                    b.component_quantity / NULLIF(b.prepack_total_quantity, 0),
                2)
            ELSE ROUND(b.net_price * b.broker_fee_percent * b.calculated_remaining_quantity / 1000, 2)
        END as broker_fee_amount,

        CASE
            WHEN b.row_type = 'PARENT' THEN 0
            WHEN b.row_type = 'CHILD' THEN
                ROUND(
                    COALESCE(parent_costs.parent_freight_amount, 0) *
                    b.component_quantity / NULLIF(b.prepack_total_quantity, 0),
                2)
            ELSE ROUND(b.freight_rate * b.calculated_remaining_quantity, 2)
        END as freight_amount

    FROM base_enriched b
    LEFT JOIN prepack_parent_costs parent_costs
        ON b.purchase_document_id = parent_costs.purchase_document_id
        AND b.purchase_line_item_id = parent_costs.purchase_line_item_id
        AND b.row_type = 'CHILD'
),

-- Aggregate exploded children's costs for prepack parents
children_totals AS (
    SELECT
        purchase_document_id,
        purchase_line_item_id,
        SUM(
            ROUND(calculated_remaining_quantity * net_price, 2)
        ) as total_children_fob_cost,
        SUM(
            ROUND(
                (calculated_remaining_quantity * net_price) +
                misc_charge_amount +
                duty_amount +
                commission_amount +
                broker_fee_amount +
                freight_amount,
                2
            )
        ) as total_children_landed_cost
    FROM with_amounts
    WHERE row_type = 'CHILD'
    GROUP BY purchase_document_id, purchase_line_item_id
)

SELECT

    -- IDs
    c.purchase_document_id,                                       -- was: DOC_NUM (EKKO-EBELN)
    c.purchase_line_item_id,                                      -- was: DOC_ITEM (EKPO-EBELP)
    c.material_id,                                                -- was: MATERIAL (EKPO-MATNR)
    c.row_type,                                                   -- to classify row type - generic, parent, child
    c.prepack_material_id,                                        -- was: ZPP_ART (from BOM explosion or self)

    -- DIM KEYS
    c.product_key,
    c.location_key,

    -- ORGANIZATIONAL DIMENSIONS
    c.company_code,                                               -- was: COMP_CODE (EKKO-BUKRS)
    c.document_type,                                              -- was: DOCTYPE (EKKO-BSART)
    c.store_number,                                               -- was: PLANT (EKPO-WERKS)
    c.purchasing_org,                                             -- was: PURCH_ORG (EKKO-EKORG)
    c.purchasing_group,                                           -- was: PUR_GROUP (EKKO-EKGRP)
    c.vendor_id,                                                  -- was: VENDOR (EKKO-LIFNR)
    c.secondary_vendor_id,                                        -- was: ZAGENT (EKPA-LIFN2)
    c.storage_location,                                           -- was: STOR_LOC (EKPO-LGORT)

    -- STORE/CHANNEL ATTRIBUTES
    c.distribution_channel,                                       -- was: DISTR_CHAN (T001W-VTWEG via store)
    c.sales_organization,                                         -- was: SALESORG (T001W-VKORG via store)

    -- MATERIAL PROPERTIES
    c.material_category,                                          -- was: not in original (MARA-ATTYP)
    c.color_code,                                                 -- was: ZCOLORCD (MARA-COLOR)
    c.size,                                                       -- was: ZSIZEKEY (T_PRODUCT)
    c.base_uom,                                                   -- was: BASE_UOM (EKPO-MEINS)

    -- DATES
    c.document_date,                                              -- was: DOC_DATE (EKKO-BEDAT)
    c.expected_delivery_date,                                     -- was: CALDAY (EKET-EINDT)
    c.original_ship_date,                                         -- was: ZSHPDT (EKPO-SHPDT)
    c.revised_ship_date,                                          -- was: ZSHPD2 (EKPO-SHPD2)
    --c.estimated_goods_receipt_date,                               -- was: ZESTGR_DT (change to JDA's asnheader.estimatedgrdate)
    c.in_store_date,                                              -- was: ZIN_DATE (EKKO-IHRAN)

    -- CURRENCY
    c.document_currency,                                          -- was: DOC_CURRCY (EKKO-WAERS)
    c.local_currency,                                             -- was: LOC_CURRCY (T001-WAERS)
    c.currency_type,                                              -- was: CURTYPE ('10' if <>USD, '20' if USD)

    -- QUANTITIES - POPULATED BY ROW TYPE
    -- For GENERIC and CHILD rows (populate CPOPOQDVBU)
    CASE
        WHEN c.row_type IN ('GENERIC', 'CHILD')
        THEN c.calculated_remaining_quantity
        ELSE 0
    END as remaining_quantity,                                     -- was: CPOPOQDVBU

    -- For PARENT rows only (populate ZPOPQTY)
    CASE
        WHEN c.row_type = 'PARENT'
        THEN c.calculated_remaining_quantity
        ELSE 0
    END as remaining_quantity_prepack,                             -- was: ZPOPQTY

    -- PRICING BASE (for debugging/validation)
    c.net_price,                                                  -- was: not in original; keeping for debug (EKPO-NETPR abs)
    c.price_unit,                                                 -- was: not in original; keeping for debug (EKPO-PEINH)

    -- CONDITION RATES (%)
    c.misc_charge_percent,                                        -- was: ZK_MISPER (KONV-KBETR for ZMIS)
    c.duty_percent,                                               -- was: ZK_DUTPER (KONV-KBETR for ZDUT)
    c.commission_percent,                                         -- was: ZK_COMPER (KONV-KBETR for ZCOM)
    c.broker_fee_percent,                                         -- was: ZK_BROPER (KONV-KBETR for ZBRO)

    -- CONDITION AMOUNTS ($)
    c.misc_charge_amount,                                         -- was: ZK_MISAMT
    c.duty_amount,                                                -- was: ZK_DUTAMT
    c.commission_amount,                                          -- was: ZK_COMAMT
    c.broker_fee_amount,                                          -- was: ZK_BROAMT
    c.freight_amount,                                             -- was: ZK_FRAAMT

    -- FOB COST VALUES - BY ROW TYPE
    -- For GENERIC and CHILD rows (populate CPOPOQDVPV)
    CASE
        WHEN c.row_type IN ('GENERIC', 'CHILD')
        THEN ROUND(c.calculated_remaining_quantity * c.net_price, 2)
        ELSE 0
    END as remaining_amount,                                       -- was: CPOPOQDVPV

    -- For PARENT rows only (populate ZPOPFOBCT)
    CASE
        WHEN c.row_type = 'PARENT'
        THEN COALESCE(ct.total_children_fob_cost, 0)
        ELSE 0
    END as remaining_amount_prepack,                               -- was: ZPOPFOBCT

    -- LANDED COST VALUES - BY ROW TYPE
    -- For GENERIC and CHILD rows (populate ZOPLDCST)
    CASE
        WHEN c.row_type IN ('GENERIC', 'CHILD')
        THEN ROUND(
            (c.calculated_remaining_quantity * c.net_price) +
            c.misc_charge_amount +
            c.duty_amount +
            c.commission_amount +
            c.broker_fee_amount +
            c.freight_amount,
            2
        )
        ELSE 0
    END as remaining_landed_cost,  -- was: ZOPLDCST: product cost + all costs required to 'land' the item at location

    -- For PARENT rows only (populate ZPOPLDCST)
    CASE
        WHEN c.row_type = 'PARENT'
        THEN COALESCE(ct.total_children_landed_cost, 0)
        ELSE 0
    END as remaining_landed_cost_prepack,                           -- was: ZPOPLDCST

    -- RETAIL VALUE
    CASE
        WHEN c.row_type = 'PARENT' THEN 0
        ELSE ROUND(c.calculated_remaining_quantity * COALESCE(c.initial_price, 0), 2)
    END as remaining_retail_value,                                 -- was: ZOP_RTL

    -- INITIAL PRICE
    CASE
        WHEN c.row_type = 'PARENT' THEN 0
        ELSE c.initial_price
    END as initial_price,                                          -- was: ZINIT_PR (T_PRICING.amount of KNART='ZOPR')

    -- SHIPPING & LOGISTICS
    c.shipping_instructions,                                      -- was: ZPOEVERS (EKPO-EVERS)
    c.item_shipping_method,                                       -- was: ZEXPVZ (EKPO-EXPVZ)

    -- FOREIGN TRADE
    c.commodity_code,                                              -- was: ZC_WSTAW (EIPO-STAWN)
    c.material_origin_country,                                    -- was: ZHERKL (EIPO-HERKL)
    c.incoterms,                                                  -- was: INCOTERMS (EKKO-INCO1)

    -- INDICATORS & FLAGS
    c.sourcing_type,                                              -- was: ZPO_IMDO (from KALSM)
    c.document_release_indicator,                                  -- was: ZC_FRGKE (EKKO-FRGKE)
    c.season_code,                                                -- was: RT_SEASON (EKKO-SAISO)
    c.season_year,                                                -- was: RT_SEAYR (EKKO-SAISJ)
    c.procurement_type,                                           -- was: ZANGNR (EKKO-ANGNR)
    CASE WHEN c.row_type = 'PARENT' THEN TRUE
    ELSE FALSE
    END AS is_prepack_parent,

    -- PLACEHOLDER FIELDS (not yet implemented)

    CURRENT_TIMESTAMP as updated_at                                -- was: UPDATE_TS

FROM with_amounts c
LEFT JOIN children_totals ct
    ON c.purchase_document_id = ct.purchase_document_id
    AND c.purchase_line_item_id = ct.purchase_line_item_id
    AND c.row_type = 'PARENT'

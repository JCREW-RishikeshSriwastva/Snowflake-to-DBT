{{ config(
    materialized='incremental',
    unique_key='pk',
    incremental_strategy='merge'
) }}

/*
    Purpose: Prepares the receipt-event grain base table for all goods receipt lines - Generic, Prepack Parent and prepack children

    Business Rules:
    - One row per receipt event (PO + line + material + document_posting_date) driven by EKBE goods receipt postings
    - received_quantity = SUM(EKBE.MENGE) per document_posting_date per PO line (actual units received on that date)
    - Prepack parents show aggregated children metrics for that receipt event
    - Generic and exploded children show line-level metrics
    - is_prepack_parent flag can be used to exclude prepack parent rows and only look at sku level rows for aggregation.

    Output Grain: One row per purchase_document_id + purchase_line_item_id + material_id + document_posting_date + row_type

    Key Adaptations for Goods Receipt Context:
    - document_posting_date: Derived from EKBE. BUDAT (actual goods receipt posting date)
    - received_quantity: SUM(EKBE.MENGE) per budat per PO+line
    - Condition amounts: Calculated using per-event receipt_quantity (not cumulative total_quantity_received)
    - Formula: condition_amount = (receipt_quantity * net_price) * condition_percent / 1000

    Downstream: goods_receipt_sku (SKU grain), goods_receipt_prepack (prepack grain)
*/

WITH base_enriched AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_purchase_order__base_enriched')) }}
    FROM {{ ref('int_purchase_order__base_enriched') }}
),

parent_prices AS (
    SELECT
        purchase_document_id,
        purchase_line_item_id,
        net_price as parent_net_price
    FROM base_enriched
    WHERE row_type = 'PARENT'
),

-- One row per goods receipt posting date per PO+line.
-- movement_type=101 (standard GR) contributes positive quantity
-- movement_type=102 (GR reversal) contributes negative quantity
-- The signed SUM produces net received quantity per date
receipt_events AS (
    SELECT
        purchase_document_id,
        purchase_line_item_id,
        document_posting_date,
        SUM(
            CASE WHEN movement_type = '101' THEN quantity ELSE -quantity END
        ) AS receipt_quantity
    FROM {{ ref('stg_sap__ekbe') }}
    WHERE purchase_event_type = '1'            -- VGABE = 1: goods receipts
      AND movement_type IN ('101', '102')      -- 101: standard GR (positive); 102: GR reversal (negative)
      AND NOT is_deleted
      {% if is_incremental() %}
      -- Only process events newer than the latest already loaded
      AND document_posting_date > (SELECT MAX(document_posting_date) FROM {{ this }})
      {% endif %}

    GROUP BY
        purchase_document_id,
        purchase_line_item_id,
        document_posting_date
),

consolidated AS (
    SELECT
        {{ dbt_utils.star(
            from=ref('int_purchase_order__base_enriched'),
            relation_alias='c',
            except=['net_price']
        ) }},

        -- EKBE receipt event: drives document_posting_date grain and per-event received quantity
        re.document_posting_date,
        re.receipt_quantity,

        -- SKU-level received units for this event:
        --   GENERIC -> receipt_quantity (PO line is itself a SKU)
        --   CHILD   -> receipt_quantity * component_quantity (prepacks received * units per prepack for this size)
        --   PARENT  -> 0 (parent rows track received_quantity_prepack separately)
        -- Defined once in this CTE so downstream amount calculations don't repeat the same CASE.
        CASE
            WHEN c.row_type = 'CHILD' THEN re.receipt_quantity * c.component_quantity
            WHEN c.row_type = 'GENERIC' THEN re.receipt_quantity
            ELSE 0
        END AS sku_received_quantity,

        -- Net price for goods receipt: CHILD rows use parent_net_price / prepack_total_quantity
        -- to avoid division-by-zero when calculated_remaining_quantity = 0 on fully received POs
        CASE
            WHEN c.row_type = 'CHILD' THEN
                ROUND(COALESCE(pp.parent_net_price, 0) / NULLIF(c.prepack_total_quantity, 0), 2)
            ELSE c.net_price
        END as net_price,

        -- Condition amounts per receipt event (BW formula: qty * net_price * pct / 1000)
        CASE
            WHEN c.row_type = 'PARENT' THEN 0
            WHEN c.row_type = 'CHILD' THEN
                ROUND((re.receipt_quantity * c.component_quantity *
                    COALESCE(pp.parent_net_price, 0) / NULLIF(c.prepack_total_quantity, 0)) * c.misc_charge_percent / 1000, 2)
            ELSE
                ROUND((re.receipt_quantity * c.net_price) * c.misc_charge_percent / 1000, 2)
        END as misc_charge_amount,

        CASE
            WHEN c.row_type = 'PARENT' THEN 0
            WHEN c.row_type = 'CHILD' THEN
                ROUND((re.receipt_quantity * c.component_quantity *
                    COALESCE(pp.parent_net_price, 0) / NULLIF(c.prepack_total_quantity, 0)) * c.duty_percent / 1000, 2)
            ELSE
                ROUND((re.receipt_quantity * c.net_price) * c.duty_percent / 1000, 2)
        END as duty_amount,

        CASE
            WHEN c.row_type = 'PARENT' THEN 0
            WHEN c.row_type = 'CHILD' THEN
                ROUND((re.receipt_quantity * c.component_quantity *
                    COALESCE(pp.parent_net_price, 0) / NULLIF(c.prepack_total_quantity, 0)) * c.commission_percent / 1000, 2)
            ELSE
                ROUND((re.receipt_quantity * c.net_price) * c.commission_percent / 1000, 2)
        END as commission_amount,

        CASE
            WHEN c.row_type = 'PARENT' THEN 0
            WHEN c.row_type = 'CHILD' THEN
                ROUND((re.receipt_quantity * c.component_quantity *
                    COALESCE(pp.parent_net_price, 0) / NULLIF(c.prepack_total_quantity, 0)) * c.broker_fee_percent / 1000, 2)
            ELSE
                ROUND((re.receipt_quantity * c.net_price) * c.broker_fee_percent / 1000, 2)
        END as broker_fee_amount,

        CASE
            WHEN c.row_type = 'PARENT' THEN 0
            WHEN c.row_type = 'CHILD' THEN
                -- Prorate parent freight by component proportion for this receipt event
                ROUND(
                    (c.freight_rate * re.receipt_quantity) *
                    c.component_quantity / NULLIF(c.prepack_total_quantity, 0),
                    2
                )
            ELSE
                ROUND(c.freight_rate * re.receipt_quantity, 2)
        END as freight_amount

    FROM base_enriched c
    -- INNER JOIN: only PO lines with actual EKBE goods receipt postings are included;
    -- also expands each consolidated row to one row per distinct receipt date
    JOIN receipt_events re
        ON c.purchase_document_id = re.purchase_document_id
        AND c.purchase_line_item_id = re.purchase_line_item_id
    LEFT JOIN parent_prices pp
        ON c.purchase_document_id = pp.purchase_document_id
        AND c.purchase_line_item_id = pp.purchase_line_item_id
        AND c.row_type = 'CHILD'
),

-- Aggregate CHILD costs per receipt event date for PARENT prepack rows
children_totals AS (
    SELECT
        c.purchase_document_id,
        c.purchase_line_item_id,
        c.document_posting_date,
        SUM(
            ROUND((c.receipt_quantity * c.component_quantity) * c.net_price, 2)
        ) as total_children_fob_cost,
        SUM(
            ROUND(
                (c.receipt_quantity * c.component_quantity * c.net_price) +
                c.misc_charge_amount +
                c.duty_amount +
                c.commission_amount +
                c.broker_fee_amount +
                c.freight_amount,
                2
            )
        ) as total_children_landed_cost
    FROM consolidated c
    WHERE c.row_type = 'CHILD'
    GROUP BY c.purchase_document_id, c.purchase_line_item_id, c.document_posting_date
)

{% if not is_incremental() %}
-- product and store CTEs are only needed for the legacy historical path.
-- For the SAP path (all_receipts), product_key and location_key are propagated
-- from base_enriched via the consolidated CTE.
, product AS (
    SELECT
        product_key,
        material_id
    FROM {{ ref('dim_product') }}
),

store AS (
    SELECT
        location_key,
        store_number
    FROM {{ ref('store') }}
),

-- Historical backfill from the legacy BW GR table (stg_edw__t_po_goods_receipt).
-- Loaded only on the first full refresh for POs with document_date < 2023-01-30.
legacy_historical AS (
    SELECT
        -- IDs
        LTRIM(l.purchase_document_id, '0')                  AS purchase_document_id,
        LTRIM(l.purchase_line_item_id, '0')                 AS purchase_line_item_id,
        l.material_id,

        -- row_type derived from ZPP_ART (prepack_material_id) equality:
        --   ZPP_ART empty/null  --> GENERIC
        --   ZPP_ART = MATERIAL  --> PARENT  (prepack header)
        --   ZPP_ART != MATERIAL --> CHILD   (component of a prepack parent)
        CASE
            WHEN LTRIM(l.prepack_material_id, '0') = ''                                         THEN 'GENERIC'
            WHEN LTRIM(l.prepack_material_id, '0') = LTRIM(l.material_id, '0')                  THEN 'PARENT'
            ELSE                                                                                      'CHILD'
        END                                                 AS row_type,

        l.prepack_material_id,

        -- Dimension keys (resolved via same dim models as SAP path)
        p.product_key,
        s.location_key,

        -- Organizational dimensions
        l.company_code,
        l.document_type,
        l.store_number,
        l.purchasing_org,
        l.purchasing_group,
        l.vendor_id,
        l.secondary_vendor_id,
        l.storage_location,
        l.distribution_channel,
        l.sales_organization,

        -- Material properties
        NULL                                                AS material_category,   -- not available in legacy BW source
        l.color_code,
        l.size_key                                          AS size,
        l.base_uom,

        -- Dates
        l.document_date,
        l.expected_delivery_date,
        l.calendar_day AS document_posting_date,
        l.original_ship_date,
        l.revised_ship_date,
        l.in_store_date,

        -- Currency
        l.document_currency,
        l.local_currency,
        l.currency_type,

        -- Quantities (received; expected not available in legacy GR table)
        l.received_quantity,
        l.received_quantity_prepack,
        NULL::NUMBER                                        AS expected_quantity,
        NULL::NUMBER                                        AS expected_quantity_prepack,

        -- Pricing (not stored in legacy GR table)
        NULL::NUMBER                                        AS net_price,
        NULL::NUMBER                                        AS price_unit,

        -- Condition rates (%)
        l.misc_charge_percent,
        l.duty_percent,
        l.commission_percent,
        l.broker_fee_percent,

        -- Condition amounts ($)
        l.misc_charge_amount,
        l.duty_amount,
        l.commission_amount,
        l.broker_fee_amount,
        l.freight_amount,

        -- Received & GR amounts
        l.goods_receipt_amount                              AS received_amount,
        0                                                   AS received_amount_prepack,
        l.goods_receipt_amount,
        l.goods_receipt_landed_cost,
        COALESCE(l.zppogrdlv, 0)                            AS goods_receipt_landed_cost_prepack,

        ROUND(l.received_quantity * l.initial_price, 2)    AS received_retail_value,

        l.initial_price,

        -- Logistics
        l.shipping_instructions,
        l.item_shipping_method,
        l.commodity_code,
        l.material_origin_country,
        l.incoterms,

        -- Indicators & flags
        l.sourcing_type,
        l.document_release_indicator,
        l.season_code,
        l.season_year,
        l.procurement_type,

        CASE
            WHEN LTRIM(l.prepack_material_id, '0') = LTRIM(l.material_id, '0') THEN TRUE
            ELSE FALSE
        END AS is_prepack_parent,
        TRUE AS is_legacy_data,

        l.updated_at

    FROM {{ ref('stg_edw__t_po_goods_receipt') }} l
    LEFT JOIN product p ON p.material_id = l.material_id
    LEFT JOIN store   s ON s.store_number = l.store_number
    WHERE l.document_date < '2023-01-30'  -- All GR events for POs created before the SAP data cutoff
)
{% endif %}
,

all_receipts AS (

SELECT

    -- IDs
    c.purchase_document_id,                                       -- was: DOC_NUM (EKKO-EBELN)
    c.purchase_line_item_id,                                      -- was: DOC_ITEM (EKPO-EBELP)
    c.material_id,                                                -- was: MATERIAL (EKPO-MATNR)
    c.row_type,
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
    c.expected_delivery_date,                                     -- was: SCL_DELDAT (EKET-EINDT)
    c.document_posting_date,                                      -- was: CALDAY; (EKBE. BUDAT)
    c.original_ship_date,                                         -- was: ZSHPDT (EKPO-SHPDT)
    c.revised_ship_date,                                          -- was: ZSHPD2 (EKPO-SHPD2)
    c.in_store_date,                                              -- was: ZIN_DATE (EKKO-IHRAN)

    -- CURRENCY
    c.document_currency,                                          -- was: DOC_CURRCY (EKKO-WAERS)
    c.local_currency,                                             -- was: LOC_CURRCY (T001-WAERS)
    c.currency_type,                                              -- was: CURTYPE ('10' if <>USD, '20' if USD)

    -- QUANTITIES - RECEIVED (per receipt event: SUM of EKBE.MENGE for this BUDAT)
    c.sku_received_quantity as received_quantity,                 -- was: CPGRPDVBU (EKBE.MENGE summed per budat)

    CASE
        WHEN c.row_type = 'PARENT'
        THEN c.receipt_quantity
        ELSE 0
    END as received_quantity_prepack,                             -- was: ZPGRQTY (prepack units received on document_posting_date)

    CASE
        WHEN c.row_type IN ('GENERIC', 'CHILD') THEN c.total_quantity
        ELSE 0
    END as expected_quantity,                                     -- was: EKET-MENGE (ordered quantity)
    CASE
        WHEN c.row_type = 'PARENT' THEN c.total_quantity
        ELSE 0
    END as expected_quantity_prepack,                             -- was: EKET-MENGE for prepack

    -- PRICING BASE
    c.net_price,                                                  -- was: not in original; EKPO-NETPR abs
    c.price_unit,                                                 -- was: not in original; EKPO-PEINH

    -- CONDITION RATES (%)
    c.misc_charge_percent,                                        -- was: ZK_MISPER (KONV-KBETR for ZMIS)
    c.duty_percent,                                               -- was: ZK_DUTPER (KONV-KBETR for ZDUT)
    c.commission_percent,                                         -- was: ZK_COMPER (KONV-KBETR for ZCOM)
    c.broker_fee_percent,                                         -- was: ZK_BROPER (KONV-KBETR for ZBRO)

    -- CONDITION AMOUNTS ($) - per receipt event quantity
    c.misc_charge_amount,                                         -- was: ZK_MISAMT
    c.duty_amount,                                                -- was: ZK_DUTAMT
    c.commission_amount,                                          -- was: ZK_COMAMT
    c.broker_fee_amount,                                          -- was: ZK_BROAMT
    c.freight_amount,                                             -- was: ZK_FRAAMT

    -- RECEIVED AMOUNT (FOB) - per receipt event
    CASE
        WHEN c.row_type IN ('GENERIC', 'CHILD')
        THEN ROUND(c.sku_received_quantity * c.net_price, 2)
        ELSE 0
    END as received_amount,

    CASE
        WHEN c.row_type = 'PARENT'
        THEN COALESCE(ct.total_children_fob_cost, 0)
        ELSE 0
    END as received_amount_prepack,

    -- GOODS RECEIPT AMOUNT (FOB) - per receipt event
    CASE
        WHEN c.row_type IN ('GENERIC', 'CHILD')
        THEN ROUND(c.sku_received_quantity * c.net_price, 2)
        ELSE 0
    END as goods_receipt_amount,                                  -- was: CPGRPDVPV (receipt_quantity * net_price)

    -- LANDED COST - per receipt event
    CASE
        WHEN c.row_type IN ('GENERIC', 'CHILD')
        THEN ROUND(
            (c.sku_received_quantity * c.net_price) +
            c.misc_charge_amount +
            c.duty_amount +
            c.commission_amount +
            c.broker_fee_amount +
            c.freight_amount,
            2
        )
        ELSE 0
    END as goods_receipt_landed_cost,                             -- was: ZPOGRDLV

    CASE
        WHEN c.row_type = 'PARENT'
        THEN COALESCE(ct.total_children_landed_cost, 0)
        ELSE 0
    END as goods_receipt_landed_cost_prepack,

    -- RETAIL VALUE (per receipt event)
    CASE
        WHEN c.row_type = 'PARENT' THEN 0
        ELSE ROUND(c.sku_received_quantity * COALESCE(c.initial_price, 0), 2)
    END as received_retail_value,

    -- INITIAL PRICE
    CASE
        WHEN c.row_type = 'PARENT' THEN 0
        ELSE c.initial_price
    END as initial_price,                                         -- was: ZINIT_PR (T_PRICING.amount of KNART='ZOPR')

    -- SHIPPING & LOGISTICS
    c.shipping_instructions,                                      -- was: ZPOEVERS (EKPO-EVERS)
    c.item_shipping_method,                                       -- was: ZEXPVZ (EKPO-EXPVZ)

    -- FOREIGN TRADE
    c.commodity_code,                                             -- was: ZC_WSTAW (EIPO-STAWN)
    c.material_origin_country,                                    -- was: ZHERKL (EIPO-HERKL)
    c.incoterms,                                                  -- was: INCOTERMS (EKKO-INCO1)

    -- INDICATORS & FLAGS
    c.sourcing_type,                                              -- was: ZPO_IMDO (from KALSM)
    c.document_release_indicator,                                 -- was: ZC_FRGKE (EKKO-FRGKE)
    c.season_code,                                                -- was: RT_SEASON (EKKO-SAISO)
    c.season_year,                                                -- was: RT_SEAYR (EKKO-SAISJ)
    c.procurement_type,                                           -- was: ZANGNR (EKKO-ANGNR)
    CASE WHEN c.row_type = 'PARENT' THEN TRUE
    ELSE FALSE
    END AS is_prepack_parent,

    FALSE as is_legacy_data,

    CURRENT_TIMESTAMP as updated_at                               -- was: UPDATE_TS

FROM consolidated c
LEFT JOIN children_totals ct
    ON c.purchase_document_id = ct.purchase_document_id
    AND c.purchase_line_item_id = ct.purchase_line_item_id
    AND c.document_posting_date = ct.document_posting_date
    AND c.row_type = 'PARENT'

{% if not is_incremental() %}
UNION ALL
SELECT * FROM legacy_historical
{% endif %}

) -- end all_receipts

SELECT
    -- SURROGATE KEY
    {{ dbt_utils.generate_surrogate_key(['purchase_document_id', 'purchase_line_item_id', 'material_id', 'document_posting_date', 'row_type']) }} AS pk,

    -- PRIMARY KEY COMPONENTS (in key order)
    purchase_document_id,
    purchase_line_item_id,
    material_id,
    document_posting_date,
    row_type,

    -- REMAINING COLUMNS
    prepack_material_id,
    product_key,
    location_key,
    company_code,
    document_type,
    store_number,
    purchasing_org,
    purchasing_group,
    vendor_id,
    secondary_vendor_id,
    storage_location,
    distribution_channel,
    sales_organization,
    material_category,
    color_code,
    size,
    base_uom,
    document_date,
    expected_delivery_date,
    original_ship_date,
    revised_ship_date,
    in_store_date,
    document_currency,
    local_currency,
    currency_type,
    received_quantity,
    received_quantity_prepack,
    expected_quantity,
    expected_quantity_prepack,
    net_price,
    price_unit,
    misc_charge_percent,
    duty_percent,
    commission_percent,
    broker_fee_percent,
    misc_charge_amount,
    duty_amount,
    commission_amount,
    broker_fee_amount,
    freight_amount,
    received_amount,
    received_amount_prepack,
    goods_receipt_amount,
    goods_receipt_landed_cost,
    goods_receipt_landed_cost_prepack,
    received_retail_value,
    initial_price,
    shipping_instructions,
    item_shipping_method,
    commodity_code,
    material_origin_country,
    incoterms,
    sourcing_type,
    document_release_indicator,
    season_code,
    season_year,
    procurement_type,
    is_prepack_parent,
    is_legacy_data,
    updated_at

FROM all_receipts

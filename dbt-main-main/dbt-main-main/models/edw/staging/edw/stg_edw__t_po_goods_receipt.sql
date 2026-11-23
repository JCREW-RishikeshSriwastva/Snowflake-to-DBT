WITH 
    source AS (
        SELECT 
            -- Common columns (same as t_po_open_order)
            COMP_CODE,
            CURTYPE,
            DISTR_CHAN,
            DOC_NUM,
            DOCTYPE,
            MAT_SALES,
            MATERIAL,
            PLANT,
            PUR_GROUP,
            PURCH_ORG,
            RT_SEASON,
            RT_SEAYR,
            SALESORG,
            STOR_LOC,
            VENDOR,
            ZAGENT,
            ZPO_IMDO,
            MOVETYPE,
            INCOTERMS,
            GR_RE_IND,
            ZC_WSTAW,
            DOC_ITEM,
            DOC_DATE,
            ZANGNR,
            ZCOLORCD,
            ZCOMPS_CD,
            ZDAYNUM_S,
            ZDAYNUMNS,
            ZFISCQTR,
            ZFISCSSN,
            ZFISCWEEK,
            ZHERKL,
            ZIN_DATE,
            ZPOEVERS,
            ZPP_ART,
            ZSHPD2,
            ZSHPDT,
            ZSIZEKEY,
            ZC_FRGKE,
            ZINIT_PR,
            ZK_MISAMT,
            DOC_CURRCY,
            ZK_DUTAMT,
            ZK_COMAMT,
            ZK_BROAMT,
            ZK_FRAAMT,
            ZK_MISPER,
            ZK_DUTPER,
            ZK_COMPER,
            ZK_BROPER,
            CALDAY,
            BASE_UOM,
            ZFACTORY,
            UPDATE_TS,
            LOC_CURRCY,
            FISCPER,
            FISCPER3,
            FISCYEAR,
            ZWKNUM_S,
            ZWKNUMNS,
            ZPOIND,
            SCL_DELDAT,
            ZEXPVZ,
            DOC_RLDATE,
            ZORGPURLC,
            -- Goods receipt specific columns
            CPGRPDVBU,
            CPGRPDVPV,
            ZPGRQTY,
            ZPOGRDLV,
            ZDEFCTQTY,
            ZOVR_QTY,
            RTGRPDVSV,
            ZGRB01AUC,
            ZGRINAAUC,
            ZGRINJAUC,
            ZPPGRB01,
            ZPPGRINA,
            ZPPGRINJ,
            ZPPOGRDLV,
            ZPPOGRFOB
        FROM {{ source('edw', 't_po_goods_receipt') }}
    ),

renamed AS (
    SELECT
        -- Primary key components
        COALESCE(DOC_NUM, '') AS purchase_document_id,
        COALESCE(DOC_ITEM, '') AS purchase_line_item_id,
        COALESCE(MATERIAL, '') AS material_id,

        -- Identifiers
        COALESCE(ZPP_ART, '') AS prepack_material_id,
        COALESCE(MAT_SALES, '') AS material_sales_id,

        -- Organizational dimensions
        COALESCE(COMP_CODE, '') AS company_code,
        COALESCE(DOCTYPE, '') AS document_type,
        COALESCE(PLANT, '') AS store_number,
        COALESCE(PURCH_ORG, '') AS purchasing_org,
        COALESCE(PUR_GROUP, '') AS purchasing_group,
        COALESCE(VENDOR, '') AS vendor_id,
        COALESCE(ZAGENT, '') AS secondary_vendor_id,
        COALESCE(MOVETYPE, '') AS movement_type,
        COALESCE(STOR_LOC, '') AS storage_location,

        -- Store/channel attributes
        COALESCE(DISTR_CHAN, '') AS distribution_channel,
        COALESCE(SALESORG, '') AS sales_organization,

        -- Material attributes
        COALESCE(ZCOLORCD, '') AS color_code,
        COALESCE(ZSIZEKEY, '') AS size_key,
        COALESCE(BASE_UOM, '') AS base_uom,

        -- Date dimensions
        TRY_TO_DATE(DOC_DATE, 'YYYYMMDD') AS document_date,
        TRY_TO_DATE(SCL_DELDAT, 'YYYYMMDD') AS expected_delivery_date,
        TRY_TO_DATE(ZSHPDT, 'YYYYMMDD') AS original_ship_date,
        TRY_TO_DATE(ZSHPD2, 'YYYYMMDD') AS revised_ship_date,
        TRY_TO_DATE(ZIN_DATE, 'YYYYMMDD') AS in_store_date,
        TRY_TO_DATE(DOC_RLDATE, 'YYYYMMDD') AS release_date,

        -- Calendar/fiscal attributes
        TRY_TO_DATE(CALDAY, 'YYYYMMDD') AS calendar_day,
        COALESCE(FISCPER, '') AS fiscal_period,
        COALESCE(FISCPER3, '') AS fiscal_period_number,
        COALESCE(NULLIF(TRIM(FISCYEAR), ''), 0) AS fiscal_year,
        COALESCE(ZFISCQTR, '') AS fiscal_quarter,
        COALESCE(ZFISCSSN, '') AS fiscal_season,
        COALESCE(ZFISCWEEK, '') AS fiscal_week,
        COALESCE(NULLIF(TRIM(ZDAYNUM_S), ''), 0) AS day_number_shifted,
        COALESCE(NULLIF(TRIM(ZDAYNUMNS), ''), 0) AS day_number_nonshift,
        COALESCE(NULLIF(TRIM(ZWKNUM_S), ''), 0) AS week_number_shifted,
        COALESCE(NULLIF(TRIM(ZWKNUMNS), ''), 0) AS week_number_nonshift,

        -- Currency
        COALESCE(DOC_CURRCY, '') AS document_currency,
        COALESCE(LOC_CURRCY, '') AS local_currency,
        COALESCE(CURTYPE, '') AS currency_type,

        -- Goods receipt quantities (CPGRPDVBU, CPGRPDVPV, ZPGRQTY)
        COALESCE(NULLIF(TRIM(CPGRPDVBU), ''), 0) AS received_quantity,
        COALESCE(NULLIF(TRIM(CPGRPDVPV), ''), 0) AS goods_receipt_amount,
        COALESCE(NULLIF(TRIM(ZPGRQTY), ''), 0) AS received_quantity_prepack,

        -- Condition rates (%)
        COALESCE(NULLIF(TRIM(ZK_MISPER), ''), 0) AS misc_charge_percent,
        COALESCE(NULLIF(TRIM(ZK_DUTPER), ''), 0) AS duty_percent,
        COALESCE(NULLIF(TRIM(ZK_COMPER), ''), 0) AS commission_percent,
        COALESCE(NULLIF(TRIM(ZK_BROPER), ''), 0) AS broker_fee_percent,

        -- Condition amounts ($)
        COALESCE(NULLIF(TRIM(ZK_MISAMT), ''), 0) AS misc_charge_amount,
        COALESCE(NULLIF(TRIM(ZK_DUTAMT), ''), 0) AS duty_amount,
        COALESCE(NULLIF(TRIM(ZK_COMAMT), ''), 0) AS commission_amount,
        COALESCE(NULLIF(TRIM(ZK_BROAMT), ''), 0) AS broker_fee_amount,
        COALESCE(NULLIF(TRIM(ZK_FRAAMT), ''), 0) AS freight_amount,

        -- Goods receipt landed cost
        COALESCE(NULLIF(TRIM(ZPOGRDLV), ''), 0) AS goods_receipt_landed_cost,

        -- Initial price
        COALESCE(NULLIF(TRIM(ZINIT_PR), ''), 0) AS initial_price,

        -- Shipping & logistics
        COALESCE(ZPOEVERS, '') AS shipping_instructions,
        COALESCE(ZEXPVZ, '') AS item_shipping_method,
        COALESCE(GR_RE_IND, '') AS goods_received_indicator,

        -- Foreign trade
        COALESCE(ZC_WSTAW, '') AS commodity_code,
        COALESCE(ZHERKL, '') AS material_origin_country,
        COALESCE(INCOTERMS, '') AS incoterms,

        -- Indicators & flags
        COALESCE(ZPO_IMDO, '') AS sourcing_type,
        COALESCE(ZC_FRGKE, '') AS document_release_indicator,
        COALESCE(RT_SEASON, '') AS season_code,
        COALESCE(TRIM(RT_SEAYR), '') AS season_year,
        COALESCE(ZANGNR, '') AS procurement_type,
        CASE WHEN COALESCE(ZPOIND, '') = 'X' THEN 'X' ELSE NULL END AS next_po_indicator,

        -- Goods receipt specific
        COALESCE(NULLIF(TRIM(ZORGPURLC), ''), 0) AS original_purchase_value,
        COALESCE(NULLIF(TRIM(ZDEFCTQTY), ''), 0) AS defective_unit_quantity,
        COALESCE(NULLIF(TRIM(ZOVR_QTY), ''), 0) AS overage_quantity,

        -- Placeholder fields
        COALESCE(ZCOMPS_CD, '') AS comp_store_code,
        COALESCE(ZFACTORY, '') AS factory_id,

        -- Columns to be renamed after confirmation from BI about need
        COALESCE(NULLIF(TRIM(RTGRPDVSV), ''), 0) AS RTGRPDVSV,
        COALESCE(NULLIF(TRIM(ZGRB01AUC), ''), 0) AS ZGRB01AUC,
        COALESCE(NULLIF(TRIM(ZGRINAAUC), ''), 0) AS ZGRINAAUC,
        COALESCE(NULLIF(TRIM(ZGRINJAUC), ''), 0) AS ZGRINJAUC,
        COALESCE(NULLIF(TRIM(ZPPGRB01), ''), 0) AS ZPPGRB01,
        COALESCE(NULLIF(TRIM(ZPPGRINA), ''), 0) AS ZPPGRINA,
        COALESCE(NULLIF(TRIM(ZPPGRINJ), ''), 0) AS ZPPGRINJ,
        COALESCE(NULLIF(TRIM(ZPPOGRDLV), ''), 0) AS ZPPOGRDLV,
        COALESCE(NULLIF(TRIM(ZPPOGRFOB), ''), 0) AS ZPPOGRFOB,

        -- Timestamp
        UPDATE_TS AS updated_at
    FROM source
)

SELECT * FROM renamed
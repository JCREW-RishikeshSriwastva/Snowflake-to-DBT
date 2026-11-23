WITH
    source AS (
        SELECT 
            {{ dbt_utils.star(from = source('edw','t_sales')) }}
        FROM {{ source('edw', 't_sales') }}
    )
SELECT
    TRY_TO_DATE(calday, 'YYYYMMDD') AS calendar_day,
    COALESCE(class_type, '') AS class_type,
    'USD' AS document_currency,
    COALESCE(distr_chan, '') AS distribution_channel,
    COALESCE(material, '') AS material_id,
    COALESCE(plant, '') AS store_number,
    COALESCE(rpa_rrc, '') AS return_reason_code,
    CASE
        WHEN LENGTH({{ adapter.quote("RPA_TNR") }}) = 10 THEN LPAD({{ adapter.quote("RPA_TNR") }}, 12, '0')
        WHEN LENGTH({{ adapter.quote("RPA_TNR") }}) > 12 THEN RIGHT({{ adapter.quote("RPA_TNR") }}, 12)
        ELSE {{ adapter.quote("RPA_TNR") }}
    END AS transaction_number,
    COALESCE(rpa_wid, '') AS pos_number,
    COALESCE(rt_season, '') AS season_code,
    TRY_CAST(rt_seayr AS INTEGER) AS season_year,
    COALESCE(salesorg, '') AS sales_organization,
    TRY_TO_DATE(zbmpo_dt, 'YYYYMMDD') AS order_date,
    COALESCE(zbm_po, '') AS order_id,
    CASE WHEN COALESCE(zc_othdic, '') = 'X' THEN TRUE ELSE FALSE END AS is_discount,
    COALESCE(zdem_str, '') AS demand_store,
    CASE WHEN COALESCE(zdrtn_flg, '') = 'X' THEN TRUE ELSE FALSE END AS is_direct_return,
    COALESCE(zdr_plnt, '') AS direct_return_store,
    CASE WHEN COALESCE(zempdflg, '') = 'X' THEN TRUE ELSE FALSE END AS is_employee_discounted,
    CASE WHEN zesflag = 1 THEN TRUE WHEN zesflag = 0 THEN FALSE ELSE NULL END AS is_enterprise,
    COALESCE(zfull_loc, '') AS fulfillment_location,
    COALESCE(zmkdnstat, '') AS markdown_status,
    COALESCE(zordorgn, '') AS order_origin,
    COALESCE(zorh_id, '') AS order_header_id,
    COALESCE(zorl_id, '') AS order_line_item_id,
    COALESCE(zpk_store, '') AS pickup_store,
    COALESCE(zposcust, '') AS client_id_micros_direct,
    CASE WHEN COALESCE(zprmflg, '') = 'X' THEN TRUE ELSE FALSE END AS is_promo,
    CASE WHEN COALESCE(zretflg, '') = 'X' THEN TRUE ELSE FALSE END AS is_return,
    CASE WHEN zship_flg = 1 THEN TRUE WHEN zship_flg = 0 THEN FALSE ELSE NULL END AS is_ship,
    CASE WHEN COALESCE(zstsflag, '') = 'T' THEN TRUE WHEN COALESCE(zstsflag, '') = 'F' THEN FALSE ELSE NULL END AS is_ship_to_store,
    COALESCE(ztrnkey, '') AS transaction_key_client_id,
    COALESCE(zvmsta, '') AS dc_specific_article_status,
    COALESCE(zzempno, '') AS commission_associate_number,
    net_price,
    rpa_cst AS sales_in_cost_value,
    rpa_rea AS discount_value,
    rpa_rlq AS sales_quantity_in_sales_unit,
    rpa_sat AS sales_at_retail_value,
    {{ adapter.quote("ZHXNGRTE") }} AS exchange_rate_non_us_currency,
    zinit_pr AS initial_ticket_price,
    zk_othdic AS other_discounts,
    zorgsallc AS sales_value_original_price,
    zovramnt AS overwrite_amount,
    zsldprc AS sold_at_price,
    zvrretail AS virtual_retail_price,
    update_ts AS updated_at
FROM source
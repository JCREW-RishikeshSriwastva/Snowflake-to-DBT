WITH 
    source AS (
        SELECT 
            {{ dbt_utils.star(from=source('edw', 't_demand')) }}
        FROM {{ source('edw', 't_demand') }}
    )

SELECT
    COALESCE(zbm_po, '') AS order_id,
    COALESCE(material, '') AS material_id,
    COALESCE(zorh_id, '') AS order_header_id,
    COALESCE(zorl_id, '') AS order_line_item_id,
    COALESCE(ztype_cd, '') AS type_code,
    COALESCE(zzempno, '') AS commission_associate_number,
    TRY_TO_DATE(zcalday, 'YYYYMMDD') AS order_date,
    COALESCE(zfull_loc, '') AS physical_origin_id,
    CASE
        WHEN zpromo IS NOT NULL THEN TRUE
        ELSE FALSE
    END AS is_promo,
    COALESCE(zpk_store, '') AS pickup_store,
    CASE 
        WHEN zesflag = 1 THEN TRUE 
        WHEN zesflag = 0 THEN FALSE 
    END AS is_enterprise,
    COALESCE(zsap_nbr, '') AS employee_number,
    COALESCE(zolsh_dt, '') AS ship_date,
    COALESCE(calday, '') AS calendar_day,
    COALESCE(class_type, '') AS class_type,
    COALESCE(rt_season, '') AS season_code,
    TRY_CAST(rt_seayr AS INTEGER) AS season_year,
    COALESCE(zmkdnstat, '') AS markdown_status,
    COALESCE(zordorgn, '') AS order_origin,
    COALESCE(zret_reas, '') AS return_reason_code,
    COALESCE(zstat_cd, '') AS status_code,
    COALESCE({{ adapter.quote("ZLIST_PR") }} , 0)   AS initial_ticket_price,
    update_ts AS updated_at,
    CASE 
        WHEN zsap_nbr IS NOT NULL THEN TRUE 
        ELSE FALSE
    END AS is_employee_discounted
FROM source
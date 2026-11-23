WITH source AS (
    SELECT 
        {{dbt_utils.star(from=source('edw', 't_alliance'))}}
    FROM {{ source('edw', 't_alliance') }}
),

casted AS (
    SELECT
        DATE(calday,'YYYYMMDD') AS calendar_day,
        comp_code as company_code,
        distr_chan as distribution_channel,
        plant as store_number,
        plantcat as store_category,
        postal_cd as postal_code,
        rt_cctype,
        rt_paymeth,
        rt_posproc,
        rt_salegro,
        rt_salesno as associate_number,
        rt_salesno__0plant,
        rt_salesno__zstatus,
        rt_salhour,
        rt_saltyp,
        salesorg,
        time,
        weekday1,
        zapp_type,
        zcity,
        zc_dischn,
        zmdinjc,
        zplant,
        CAST(rt_nosalre AS INTEGER) AS rt_nosalre,
        CAST(zcdr_nqc AS INTEGER) AS number_of_applications,
        CAST(zcdr_tqc AS INTEGER) AS zcdr_tqc,
        CAST(zcnt_app AS INTEGER) AS zcnt_app,
        CAST(zcount AS INTEGER) AS zcount,
        CAST(zcount_cd AS INTEGER) AS zcount_cd,
        CAST(update_ts AS timestamp_tz) AS updated_at
    FROM source
)

SELECT * FROM casted
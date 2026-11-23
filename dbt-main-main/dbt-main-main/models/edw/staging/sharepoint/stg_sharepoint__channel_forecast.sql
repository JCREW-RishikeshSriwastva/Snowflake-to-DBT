{{
    config(
        materialized = 'incremental',
        unique_key='pk',
        incremental_strategy='merge',
        full_refresh = false,
        on_schema_change = 'sync_all_columns'

    )
}}

WITH source AS (
    SELECT * FROM {{ source('src_sharepoint_pbi', 'channel_forecast') }}
),

renamed_forecast_updates AS (
    SELECT
        TO_DATE(LEFT(REPLACE(date,'-',''),8), 'YYYYMMDD') as date_day,
        channel as distribution_channel,
        CASE
            WHEN channel = 'I0' THEN 'Direct'
            WHEN channel = 'F4' THEN 'Factory'
            WHEN channel = 'I4' THEN 'Factory.com'
            WHEN channel = 'R6' THEN 'Madewell'
            WHEN channel = 'I6' THEN 'Madewell.com'
            WHEN channel = 'R3' THEN 'Retail'
        END AS distribution_channel_text,
        version,
        CAST(net_sls AS NUMBER(38,2)) AS net_sales_forecast_budget,
        CAST(net_sls_comp AS NUMBER(38,0)) AS net_sls_comp_forecast_budget,
        -- where's net sales comp %
        CAST(gm AS NUMBER(38,2)) AS gm_forecast_budget,
        CAST(gm_perc AS NUMBER(38,4)) AS gm_percentage_forecast_budget,
        CAST(gm_comp AS NUMBER(38,4)) AS gm_comp_forecast_budget,
        -- where's gm_comp %, what's gm_comp
        CAST(units AS NUMBER(38,0)) AS net_sales_units_forecast_budget,
        CAST(dmd AS NUMBER(38,2)) AS dmd_forecast_budget,
        CAST(dmd_gm AS NUMBER(38,2)) AS dmd_gm_forecast_budget,
        CAST(dmd_gm_perc AS NUMBER(38,4)) AS dmd_gm_percentage_forecast_budget,
        CAST(net_sls_comp_ty AS NUMBER(38,2)) AS net_sales_comp_ty,
        CAST(net_sls_comp_ly AS NUMBER(38,2)) AS net_sales_comp_ly,
        CAST(gm_comp_ty AS NUMBER(38,2)) AS gm_comp_ty,
        CAST(gm_comp_ly AS NUMBER(38,2)) AS gm_comp_ly,
        CAST(rtns_r AS NUMBER(38,2)) AS locked_fcst_sales_f1,
        CAST(shipped_r AS NUMBER(38,2)) AS locked_fcst_sales_f2,
        CAST(traffic_count_comp AS NUMBER(38,0)) AS locked_fcst_gm_f1,
        CAST(traffic_count_comp_ly AS NUMBER(38,0)) AS locked_fcst_gm_f2,
        CAST(trans_count_ly AS NUMBER(38,0)) AS locked_fin_adj_fcst_sales,
        CAST(traffic_count_ly AS NUMBER(38,0)) AS locked_fin_adj_fcst_sales_f1,
        CAST(dmd_r_ly AS NUMBER(38,2)) AS locked_fin_adj_fcst_sales_f2,
        CAST(net_r_ly AS NUMBER(38,2)) AS locked_fin_adj_fcst_gm,
        CAST(net_u_ly AS NUMBER(38,0)) AS locked_fin_adj_fcst_gm_f1,
        CAST(locked_fin_adj_fcst_gm_f_2 AS NUMBER(38,2)) AS locked_fin_adj_fcst_gm_f2,
        CAST(traffic_count AS NUMBER(38,0)) AS traffic_forecast_ty,
        CAST(trans_count AS NUMBER(38,0)) AS trans_forecast_ty,
        CAST(net_u AS NUMBER(38,0)) AS unit_net_sales_forecast_ty,
        CAST(dmd_u AS NUMBER(38,0)) AS unit_demand_forecast_ty,
        -- Names kept to match the internal system; consumers understand these names.
        CAST(net_r_fp AS NUMBER(38,2)) AS net_r_fp,
        CAST(net_r_pos AS NUMBER(38,2)) AS net_r_pos,
        CAST(net_r_md AS NUMBER(38,2)) AS net_r_md,
        CAST(gm_fp AS NUMBER(38,2)) AS gm_fp,
        CAST(gm_pos AS NUMBER(38,2)) AS gm_pos,
        CAST(gm_md AS NUMBER(38,2)) AS gm_md,
        net_u_fp,
        net_u_pos,
        net_u_md,
        CAST(dmd_r_fp AS NUMBER(38,2)) AS dmd_r_fp,
        CAST(dmd_r_pos AS NUMBER(38,2)) AS dmd_r_pos,
        CAST(dmd_r_md AS NUMBER(38,2)) AS dmd_r_md,
        CAST(dmd_gm_fp AS NUMBER(38,2)) AS dmd_gm_fp,
        CAST(dmd_gm_pos AS NUMBER(38,2)) AS dmd_gm_pos,
        CAST(dmd_gm_md AS NUMBER(38,2)) AS dmd_gm_md,
        dmd_u_fp,
        dmd_u_pos,
        dmd_u_md,
        CURRENT_TIMESTAMP() AS updated_at
    FROM source
)

SELECT         
   {{ dbt_utils.generate_surrogate_key(['date_day', 'distribution_channel', 'version']) }} AS pk,
    *
FROM renamed_forecast_updates
{% if is_incremental() %}
    WHERE renamed_forecast_updates.updated_at > (SELECT MAX(updated_at) FROM {{ this }} )
{% endif %}
{{
    config(
        materialized = 'incremental',
        unique_key = 'pk',
        incremental_strategy = 'merge'
    )
}}
/*
    Logic: This model pulls from the historical EDW source and from the new sharepoint staging model
      On full-refresh: 
        1. Take all data from T_Forecast_Budget & stg_sharepoint__channel_forecast
        2. Union data sets together and filter out bad records from historical data
        3. When same rows exist in both old source v. new, take from new source

      On incremental refresh:
        1. Take all changed rows from stg_sharepoint__channel_forecast
        2. Merge into model based of pk colum
*/
WITH forecast_updates AS (
    SELECT 
        {{ dbt_utils.star(from=ref('stg_sharepoint__channel_forecast'), quote_identifiers=False) }}
    FROM {{ ref('stg_sharepoint__channel_forecast') }}
),

forecast_budget_historical AS (
    SELECT 
        {{ dbt_utils.star(from=ref('stg_edw__t_forecast_budget'), quote_identifiers=False) }}
    FROM {{ ref('stg_edw__t_forecast_budget') }} 
    WHERE (date_day != '2000-01-01' AND date_day IS NOT NULL)
        AND version IS NOT NULL
),

forecast_budget_current AS (
    SELECT
        pk,
        date_day,
        distribution_channel,
        distribution_channel_text,
        version,
        net_sales_forecast_budget,
        net_sls_comp_forecast_budget,
        gm_forecast_budget,
        gm_percentage_forecast_budget,
        gm_comp_forecast_budget,
        net_sales_units_forecast_budget,
        dmd_forecast_budget,
        dmd_gm_forecast_budget,
        dmd_gm_percentage_forecast_budget,
        net_sales_comp_ty,
        net_sales_comp_ly,
        gm_comp_ty,
        gm_comp_ly,
        locked_fcst_sales_f1,
        locked_fcst_sales_f2,
        locked_fcst_gm_f1,
        locked_fcst_gm_f2,
        locked_fin_adj_fcst_sales,
        locked_fin_adj_fcst_sales_f1,
        locked_fin_adj_fcst_sales_f2,
        locked_fin_adj_fcst_gm,
        locked_fin_adj_fcst_gm_f1,
        locked_fin_adj_fcst_gm_f2,
        traffic_forecast_ty,
        trans_forecast_ty,
        unit_net_sales_forecast_ty,
        unit_demand_forecast_ty,
        net_r_fp,
        net_r_pos,
        net_r_md,
        gm_fp,
        gm_pos,
        gm_md,
        net_u_fp,
        net_u_pos,
        net_u_md,
        dmd_r_fp,
        dmd_r_pos,
        dmd_r_md,
        dmd_gm_fp,
        dmd_gm_pos,
        dmd_gm_md,
        dmd_u_fp,
        dmd_u_pos,
        dmd_u_md,
        NULL AS spread,
        updated_at
    FROM forecast_updates
    {% if is_incremental() %}
        WHERE updated_at > (SELECT MAX(updated_at) AS max_update FROM {{ this }})
    {% endif %}
),

unioned_forecast_budget AS (
    SELECT
        *,
        'current' AS source
    FROM forecast_budget_current
    {% if not is_incremental() %}
        UNION
        SELECT
            *,
            'historical' AS source
        FROM forecast_budget_historical
    {% endif %}
),

dedup AS (
    SELECT *
    FROM unioned_forecast_budget
    WHERE date_day IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY pk
        ORDER BY
            CASE WHEN source = 'current' THEN 1 ELSE 2 END
    ) = 1
),

forecast_budget AS (
    SELECT
        pk,
        date_day,
        distribution_channel,
        distribution_channel_text,
        version,
        net_sales_forecast_budget,
        net_sls_comp_forecast_budget,
        gm_forecast_budget,
        gm_percentage_forecast_budget,
        gm_comp_forecast_budget,
        net_sales_units_forecast_budget,
        dmd_forecast_budget,
        dmd_gm_forecast_budget,
        dmd_gm_percentage_forecast_budget,
        net_sales_comp_ty,
        net_sales_comp_ly,
        gm_comp_ty,
        gm_comp_ly,
        locked_fcst_sales_f1,
        locked_fcst_sales_f2,
        locked_fcst_gm_f1,
        locked_fcst_gm_f2,
        locked_fin_adj_fcst_sales,
        locked_fin_adj_fcst_sales_f1,
        locked_fin_adj_fcst_sales_f2,
        locked_fin_adj_fcst_gm,
        locked_fin_adj_fcst_gm_f1,
        locked_fin_adj_fcst_gm_f2,
        traffic_forecast_ty,
        trans_forecast_ty,
        unit_net_sales_forecast_ty,
        unit_demand_forecast_ty,
        net_r_fp,
        net_r_pos,
        net_r_md,
        gm_fp,
        gm_pos,
        gm_md,
        net_u_fp,
        net_u_pos,
        net_u_md,
        dmd_r_fp,
        dmd_r_pos,
        dmd_r_md,
        dmd_gm_fp,
        dmd_gm_pos,
        dmd_gm_md,
        dmd_u_fp,
        dmd_u_pos,
        dmd_u_md,
        spread,
        updated_at
    FROM dedup
)

SELECT * FROM forecast_budget

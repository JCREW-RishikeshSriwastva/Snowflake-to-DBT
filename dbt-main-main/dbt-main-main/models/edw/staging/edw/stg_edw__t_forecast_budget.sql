WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('edw', 't_forecast_budget'), quote_identifiers=False) }}
    FROM {{ source('edw', 't_forecast_budget') }}
),

renamed AS (
    SELECT
        TRY_TO_DATE(calday, 'YYYYMMDD') AS date_day,
        distr_chan AS distribution_channel,
        distr_chan___t AS distribution_channel_text,
        CASE zversion
            WHEN 'FOR' THEN 'FORECAST'
            WHEN 'BUD' THEN 'BUDGET'
        END AS version,
        CAST(znsls_pl AS NUMBER(38,2)) AS net_sales_forecast_budget,
        CAST(znslsc_pl AS NUMBER(38,0)) AS net_sls_comp_forecast_budget,
        CAST(zgm_pl AS NUMBER(38,2)) AS gm_forecast_budget,
        CAST(zgmpr_pl AS NUMBER(38,4)) AS gm_percentage_forecast_budget,
        CAST(zgmcpr_pl AS NUMBER(38,4)) AS gm_comp_forecast_budget,
        CAST(znunit_pl AS NUMBER(38,0)) AS net_sales_units_forecast_budget,
        CAST(zdsls_pl AS NUMBER(38,2)) AS dmd_forecast_budget,
        CAST(zdgm_pl AS NUMBER(38,2)) AS dmd_gm_forecast_budget,
        CAST(zdgmpr_pl AS NUMBER(38,4)) AS dmd_gm_percentage_forecast_budget,
        CAST(znstyc_pl AS NUMBER(38,2)) AS net_sales_comp_ty,
        CAST(znslyc_pl AS NUMBER(38,2)) AS net_sales_comp_ly,
        CAST(zgmtyc_pl AS NUMBER(38,2)) AS gm_comp_ty,
        CAST(zgmlyc_pl AS NUMBER(38,2)) AS gm_comp_ly,
        CAST(zl_sls_f1 AS NUMBER(38,2)) AS locked_fcst_sales_f1,
        CAST(zl_sls_f2 AS NUMBER(38,2)) AS locked_fcst_sales_f2,
        CAST(zl_gm_f1 AS NUMBER(38,0)) AS locked_fcst_gm_f1,
        CAST(zl_gm_f2 AS NUMBER(38,0)) AS locked_fcst_gm_f2,
        CAST(zl_adj_s AS NUMBER(38,0)) AS locked_fin_adj_fcst_sales,
        CAST(zl_ads_f1 AS NUMBER(38,0)) AS locked_fin_adj_fcst_sales_f1,
        CAST(zl_ads_f2 AS NUMBER(38,2)) AS locked_fin_adj_fcst_sales_f2,
        CAST(zl_adj_gm AS NUMBER(38,2)) AS locked_fin_adj_fcst_gm,
        CAST(zl_adg_f1 AS NUMBER(38,0)) AS locked_fin_adj_fcst_gm_f1,
        CAST(zl_adg_f2 AS NUMBER(38,2)) AS locked_fin_adj_fcst_gm_f2,
        CAST(ztrff_ty AS NUMBER(38,0)) AS traffic_forecast_ty,
        CAST(ztrxs_ty AS NUMBER(38,0)) AS trans_forecast_ty,
        CAST(zuntfr_ty AS NUMBER(38,0)) AS unit_net_sales_forecast_ty,
        CAST(zuntdm_ty AS NUMBER(38,0)) AS unit_demand_forecast_ty,
        CAST(NULL AS NUMBER(38,2)) AS net_r_fp,
        CAST(NULL AS NUMBER(38,2)) AS net_r_pos,
        CAST(NULL AS NUMBER(38,2)) AS net_r_md,
        CAST(NULL AS NUMBER(38,2)) AS gm_fp,
        CAST(NULL AS NUMBER(38,2)) AS gm_pos,
        CAST(NULL AS NUMBER(38,2)) AS gm_md,
        CAST(NULL AS NUMBER(38,0)) AS net_u_fp,
        CAST(NULL AS NUMBER(38,0)) AS net_u_pos,
        CAST(NULL AS NUMBER(38,0)) AS net_u_md,
        CAST(NULL AS NUMBER(38,2)) AS dmd_r_fp,
        CAST(NULL AS NUMBER(38,2)) AS dmd_r_pos,
        CAST(NULL AS NUMBER(38,2)) AS dmd_r_md,
        CAST(NULL AS NUMBER(38,2)) AS dmd_gm_fp,
        CAST(NULL AS NUMBER(38,2)) AS dmd_gm_pos,
        CAST(NULL AS NUMBER(38,2)) AS dmd_gm_md,
        CAST(NULL AS NUMBER(38,0)) AS dmd_u_fp,
        CAST(NULL AS NUMBER(38,0)) AS dmd_u_pos,
        CAST(NULL AS NUMBER(38,0)) AS dmd_u_md,
        zspread AS spread,
        CURRENT_TIMESTAMP() AS updated_at
    FROM source
),

final AS (
    SELECT 
        {{ dbt_utils.generate_surrogate_key(['date_day','distribution_channel', 'version']) }} AS pk,
        *
    FROM renamed
)

SELECT * FROM final

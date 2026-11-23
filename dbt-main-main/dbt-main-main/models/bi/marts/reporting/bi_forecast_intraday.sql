{{
  config(
    materialized = "view"
  )
}}


with date_range as (
    
    select * from {{ ref('int_datetime_get_tyly_range') }} 
   
),


forecast_budgets as (

    -- get all the channel forecasts for ty ly years

    select * from {{ ref('channel_forecast')}} fcst

    inner join date_range
    on date_range.calendar_date = fcst.date_day

),


final AS (

    -- set data to final reporting names and pivot out the forecast and budget measures

    SELECT
        TO_NUMBER(TO_CHAR(date_day, 'YYYYMMDD'))  AS "Date Key",
       -- try_to_number(date_day) AS "Date Key",
        distribution_channel AS "Location Key",
        date_day AS "Date",
       -- version, replacing the version to be 'CURR' 
       'CURR' as "version"
        
        ,CASE WHEN version = 'BUDGET' THEN dmd_gm_forecast_budget ELSE null END AS "DMD_GM$_BUDGET"
	    ,CASE WHEN version = 'FORECAST' THEN dmd_gm_forecast_budget ELSE null END AS "DMD_GM$_FORECAST"
	    ,CASE WHEN version = 'BUDGET' THEN dmd_forecast_budget    ELSE null END AS dmd_r_budget
	    ,CASE WHEN version = 'FORECAST' THEN dmd_forecast_budget    ELSE null END AS dmd_r_forecast
	    ,CASE WHEN version = 'BUDGET' THEN unit_demand_forecast_ty ELSE null END AS dmd_u_budget
	    ,CASE WHEN version = 'FORECAST' THEN unit_demand_forecast_ty ELSE null END AS dmd_u_forecast

	    ,CASE WHEN version = 'BUDGET' THEN gm_forecast_budget ELSE null END AS "GM$_BUDGET"
	    ,CASE WHEN version = 'FORECAST' THEN gm_forecast_budget ELSE null END AS "GM$_FORECAST"

	    ,CASE WHEN version = 'BUDGET' THEN net_sales_forecast_budget ELSE null END AS net_r_budget
	    ,CASE WHEN version = 'FORECAST' THEN net_sales_forecast_budget ELSE null END AS net_r_forecast
	    ,CASE WHEN version = 'BUDGET' THEN unit_net_sales_forecast_ty ELSE null END AS net_u_budget
	    ,CASE WHEN version = 'FORECAST' THEN unit_net_sales_forecast_ty ELSE null END AS net_u_forecast
	    ,CASE WHEN version = 'FORECAST' THEN net_sales_comp_ty ELSE null END AS net_r_comp_forecast
	    ,CASE WHEN version = 'BUDGET' THEN net_sales_comp_ty ELSE null  END AS net_r_comp_budget

	    ,CASE WHEN version = 'FORECAST' THEN traffic_forecast_ty ELSE null  END AS traffic_count_forecast
	    ,CASE WHEN version = 'FORECAST' THEN trans_forecast_ty ELSE null END AS trans_count_forecast
	    ,CASE WHEN version = 'BUDGET' THEN traffic_forecast_ty ELSE null END AS traffic_count_budget
	    ,CASE WHEN version = 'BUDGET' THEN trans_forecast_ty ELSE null  END AS trans_count_budget

	    ,CASE WHEN version = 'FORECAST' THEN net_sales_comp_ly ELSE null  END AS net_r_comp_forecast_ly
	    ,CASE WHEN version = 'FORECAST' THEN locked_fcst_sales_f1 ELSE null END AS rtns_r_forecast
	    ,CASE WHEN version = 'FORECAST' THEN locked_fcst_sales_f2 ELSE null END AS shipped_r_forecast
	    ,CASE WHEN version = 'FORECAST' THEN locked_fcst_gm_f1 ELSE null END AS traffic_count_comp_forecast
	    ,CASE WHEN version = 'FORECAST' THEN locked_fcst_gm_f2 ELSE null END AS traffic_count_comp_forecast_ly
	    ,CASE WHEN version = 'FORECAST' THEN locked_fin_adj_fcst_sales_f1 ELSE null END AS traffic_count_forecast_ly
	    ,CASE WHEN version = 'FORECAST' THEN locked_fin_adj_fcst_sales_f2 ELSE null END AS dmd_r_forecast_ly
	    ,CASE WHEN version = 'FORECAST' THEN locked_fin_adj_fcst_gm ELSE null END AS net_r_forecast_ly
	    ,CASE WHEN version = 'FORECAST' THEN locked_fin_adj_fcst_gm_f1 ELSE null END AS net_u_forecast_ly
	    ,CASE WHEN version = 'FORECAST' THEN locked_fin_adj_fcst_sales ELSE null END AS trans_count_forecast_ly

	    ,CASE WHEN version = 'BUDGET' THEN net_sales_comp_ly ELSE null END AS net_r_comp_budget_ly
	    ,CASE WHEN version = 'BUDGET' THEN locked_fcst_sales_f1 ELSE null  END AS rtns_r_budget
	    ,CASE WHEN version = 'BUDGET' THEN locked_fcst_sales_f2 ELSE null  END AS shipped_r_budget
	    ,CASE WHEN version = 'BUDGET' THEN locked_fcst_gm_f1 ELSE null  END AS traffic_count_comp_budget
	    ,CASE WHEN version = 'BUDGET' THEN locked_fcst_gm_f2 ELSE null  END AS traffic_count_comp_budget_ly
	    ,CASE WHEN version = 'BUDGET' THEN locked_fin_adj_fcst_sales_f1 ELSE null  END AS traffic_count_budget_ly
	    ,CASE WHEN version = 'BUDGET' THEN locked_fin_adj_fcst_sales_f2 ELSE null END AS dmd_r_budget_ly
	    ,CASE WHEN version = 'BUDGET' THEN locked_fin_adj_fcst_gm ELSE null  END AS net_r_budget_ly
	    ,CASE WHEN version = 'BUDGET' THEN locked_fin_adj_fcst_gm_f1 ELSE null END AS net_u_budget_ly
	    ,CASE WHEN version = 'BUDGET' THEN locked_fin_adj_fcst_sales ELSE null END AS trans_count_budget_ly

	    ,CASE WHEN version = 'FORECAST' THEN gm_comp_ty ELSE null  END AS "GM$_COMP_FORECAST"
	    ,CASE WHEN version = 'FORECAST' THEN gm_comp_ly ELSE null  END AS "GM$_COMP_FORECAST_LY"
	    ,CASE WHEN version = 'BUDGET' THEN gm_comp_ty ELSE null  END AS "GM$_COMP_BUDGET"
	    ,CASE WHEN version = 'BUDGET' THEN gm_comp_ly ELSE null  END AS "GM$_COMP_BUDGET_LY"
    
    FROM forecast_budgets f
    
)

SELECT * FROM final

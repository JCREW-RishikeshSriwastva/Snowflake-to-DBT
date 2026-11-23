{{
  config(
    materialized = "view"
  )
}}


with date_range as (
    
    select * from {{ ref('int_datetime_get_tyly_range_up_to_yesterday') }} 

    union

    select 
        date_text,
        calendar_date
            
    from {{ ref('ref_date') }}  dates

    where calendar_date = {{ get_today_est() }}
    
),


yesterday as (

    SELECT date_text FROM {{ ref('ref_date') }} WHERE calendar_date = {{ get_today_est() }} - 1
),




forecast_budgets as (

    -- this will be updated once the new forecast model is merged into main

    select * from {{ source('edw','t_forecast_budget') }} fcst

    -- can we add a date range filter
    inner join date_range
    on date_range.date_text = fcst.calday
),


final as (

    select

    try_to_number(calday) as "Date Key",
    distr_chan as "Location Key",

    calday as "Date",
    'CURR' as "Version"

    ,case when zversion = 'BUD' then zdgm_pl else null end as "DMD_GM$_BUDGET"
    ,case when zversion = 'FOR' then zdgm_pl else null end as "DMD_GM$_FORECAST"
    ,case when zversion = 'BUD' then zdsls_pl else null end as dmd_r_budget
    ,case when zversion = 'FOR' then zdsls_pl else null end as dmd_r_forecast
    ,case when zversion = 'BUD' then zuntdm_ty else null end as dmd_u_budget
    ,case when zversion = 'FOR' then zuntdm_ty else null end as dmd_u_forecast

    ,case when zversion = 'BUD' then zgm_pl else null end as "GM$_BUDGET"
    ,case when zversion = 'FOR' then zgm_pl else null end as "GM$_FORECAST"

    ,case when zversion = 'BUD' then znsls_pl else null end as net_r_budget
    ,case when zversion = 'FOR' then znsls_pl else null end as net_r_forecast
    ,case when zversion = 'BUD' then zuntfr_ty else null end as net_u_budget
    ,case when zversion = 'FOR' then zuntfr_ty else null end as net_u_forecast
    ,case when zversion = 'FOR' then znstyc_pl else null end as net_r_comp_forecast
    ,case when zversion = 'BUD' then znstyc_pl else null end as net_r_comp_budget   --latest add


    ,case when zversion = 'FOR' then ztrff_ty else null end as traffic_count_forecast
    ,case when zversion = 'FOR' then ztrxs_ty else null end as trans_count_forecast
    ,case when zversion = 'BUD' then ztrff_ty else null end as traffic_count_budget
    ,case when zversion = 'BUD' then ztrxs_ty else null end as trans_count_budget


    ,case when zversion = 'FOR' then znslyc_pl else null end as net_r_comp_forecast_ly
    ,case when zversion = 'FOR' then zl_sls_f1 else null end as rtns_r_forecast
    ,case when zversion = 'FOR' then zl_sls_f2 else null end as shipped_r_forecast
    ,case when zversion = 'FOR' then zl_gm_f1 else null end as traffic_count_comp_forecast
    ,case when zversion = 'FOR' then zl_gm_f2 else null end as traffic_count_comp_forecast_ly
    ,case when zversion = 'FOR' then zl_ads_f1 else null end as traffic_count_forecast_ly
    ,case when zversion = 'FOR' then zl_ads_f2 else null end as dmd_r_forecast_ly
    ,case when zversion = 'FOR' then zl_adj_gm else null end as net_r_forecast_ly
    ,case when zversion = 'FOR' then zl_adg_f1 else null end as net_u_forecast_ly
    ,case when zversion = 'FOR' then zl_adj_s else null end as trans_count_forecast_ly

    ,case when zversion = 'BUD' then znslyc_pl else null end as net_r_comp_budget_ly
    ,case when zversion = 'BUD' then zl_sls_f1 else null end as rtns_r_budget
    ,case when zversion = 'BUD' then zl_sls_f2 else null end as shipped_r_budget
    ,case when zversion = 'BUD' then zl_gm_f1 else null end as traffic_count_comp_budget
    ,case when zversion = 'BUD' then zl_gm_f2 else null end as traffic_count_comp_budget_ly
    ,case when zversion = 'BUD' then zl_ads_f1 else null end as traffic_count_budget_ly
    ,case when zversion = 'BUD' then zl_ads_f2 else null end as dmd_r_budget_ly
    ,case when zversion = 'BUD' then zl_adj_gm else null end as net_r_budget_ly
    ,case when zversion = 'BUD' then zl_adg_f1 else null end as net_u_budget_ly
    ,case when zversion = 'BUD' then zl_adj_s else null end as trans_count_budget_ly

    ,case when zversion = 'FOR' then zgmtyc_pl else null end as "GM$_COMP_FORECAST"
    ,case when zversion = 'FOR' then zgmlyc_pl else null end as "GM$_COMP_FORECAST_LY"
    ,case when zversion = 'BUD' then zgmtyc_pl else null end as "GM$_COMP_BUDGET"
    ,case when zversion = 'BUD' then zgmlyc_pl else null end as "GM$_COMP_BUDGET_LY"

    -- forward only forecast days (where not actuals yet, special forward reporting in MPA)
    --,case when zversion = 'FOR' and calday > yesterday.date_text then znsls_pl else null end as net_r_forecast_fwd
    --,case when zversion = 'FOR' and calday > yesterday.date_text then znstyc_pl else null end as net_r_comp_forecast_fwd
    --,case when zversion = 'FOR' and calday > yesterday.date_text then zgm_pl else null end as gm$_forecast_fwd
    --,case when zversion = 'FOR' and calday > yesterday.date_text then zdsls_pl else null end as dmd_r_forecast_fwd

    from forecast_budgets f

    -- get yesterday on every record to check for forward looking forecasts
    CROSS JOIN yesterday

)

select * from final
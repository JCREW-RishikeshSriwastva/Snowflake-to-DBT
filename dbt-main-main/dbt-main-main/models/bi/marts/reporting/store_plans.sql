{{
  config(
    materialized = "view"
  )
}}



with date_range as (
    
    select * from {{ ref('int_datetime_get_tyly_range_up_to_yesterday') }} 
    
),


store_plans as (

    SELECT plans.*,
    TO_VARCHAR(plans.store_plan_date, 'YYYYMMDD') AS calendar_date
    FROM {{ ref('store_plan') }} plans
    INNER JOIN date_range
    ON TO_DATE(date_range.date_text, 'YYYYMMDD') = plans.store_plan_date

    -- only get the retail channels
    /*where distr_chan IN ('R3','F4','R6') these fields arent available in backend new model store_plan

    AND COMP_CODE = 'JC02' 
    AND CURTYPE IN ('20')*/

),


comp_flags as 
(
    select 
        store_number,
        date_day,
        is_ty_comp_ind,
        is_ly_comp_ind
        
    from {{ ref('int_comp_ind_shifted') }} 

    inner join date_range
    on date_range.calendar_date = date_day
    
),


final as (

    SELECT

       -- store_plans.store_plan_date as "Date Key", replaced to match the format with EDW view
        CAST(REPLACE(TO_VARCHAR(store_plans.store_plan_date, 'YYYY-MM-DD'), '-', '') AS INT) AS "Date Key",

        store_plans.store_number AS "Location Key",

        'Plan' AS "Version",

        TO_VARCHAR(store_plans.store_plan_date) AS "Date",
        store_plans.store_number AS "Store Number",

        -- convert to letters as we need to support C, N, S for week 53 years in general
        case when comp_flags.is_ty_comp_ind = true then 'C' else 'N' end AS "TY Comp Ind",
   
        -- measures

        sum(case when ip_ss = 'IP' then amount else null end) as plan_r_ip,
        sum(case when ip_ss = 'SS' then amount else null end) as plan_r_ss,
        sum(amount) as plan_r


        FROM store_plans

        --- get comp flags
        left outer join comp_flags
        ON store_plans.store_number = comp_flags.store_number
        AND store_plans.store_plan_date = comp_flags.date_day



    GROUP BY ALL

)


select * from final

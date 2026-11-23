{{
  config(
    materialized = "view"
  )
}}


-- this control compares current production EDWPRD.DATA.LKP_COMP_IND to the lkp_comp_ind dbt model
-- there are some filters on these queries to handle some uniqueness in the t_store_comp table
--    there are irelavent records store comp tables (record when the store is closed)
--    the new store comp has more records in the future that impact the current year differently
--    etc

-- note:  to get the detailed rows that are not aligned, take the snowflake query generated from this model and
--        replace: select * from final
--           with: select * from all_records where in_a = false or in_b = false order by 1


{% set old_comp %}
    
    select
        a.store_num || date_key as pk,
        date_key as date_key,
        --b.brand_id,b.distr_chnl_id,b.region_id,store_opened_date,store_closed_date,
        a.store_num as store_number,
        case when coalesce(ty_comp_ind,'') not in ('C','S') then '' else coalesce(ty_comp_ind,'') end as ty_comp_ind, 
        case when coalesce(ly_comp_ind,'') not in ('C','S') then '' else coalesce(ly_comp_ind,'') end as ly_comp_ind
    
    from edwprd.data.lkp_comp_ind A

    -- only include stores that are actually in the location table (remove junk store from the source)
    inner join edwprd.data.dim_location b
    ON a.store_num = b.store_num 
    
    -- only within the dates that the store is considered open (this tries to get rid of irrelevant records)
    where to_date(to_varchar(date_key),'YYYYMMDD') <= coalesce(store_closed_date,'2099-12-31')
    and to_date(to_varchar(date_key),'YYYYMMDD') >= coalesce(store_opened_date,'1999-12-31')

    -- only looks for comp records (as non comp are not really needed/used)
    and (coalesce(ty_comp_ind,'') in ('C','S') or coalesce(ly_comp_ind,'') in ('C','S'))

    -- only up through the current year
    and date_key <= (Select max(date_key) from {{ref('ref_date')}} 
                     where fisc_year_num = (select fisc_year_num from {{ref('ref_date')}} 
                                            where calendar_date = current_date))


{% endset %}



{% set new_comp %}

    select
        a.store_number || a.date_key as pk,
        a.date_key as date_key,
        --b.brand_id,b.distr_chnl_id,b.region_id,store_opened_date,store_closed_date,
        a.store_number as store_number,
        coalesce(ty_comp_ind,'') as ty_comp_ind, 

        -- blank out the current year's ly comp ind, as old t_store_comp will not have NY records (to make the LY comp ind on the TY record)
        case when d.fisc_year_num >= (select fisc_year_num from {{ ref('ref_date')}} where calendar_date = current_date)
             then '' 
             else coalesce(ly_comp_ind,'') 
        end as ly_comp_ind

    from {{ref('lkp_comp_ind')}} a

    -- only include stores that are actually in the location table (remove junk store from the source)
    inner join {{ref('dim_location')}} b
    on a.store_number = b.store_num

    -- get the fiscal year number for the given record's date
    inner join {{ref('ref_date')}} d
    on a.date_key = d.date_key

    -- only within the dates that the store is considered open (this tries to get rid of irrelevant records)
    where to_date(to_varchar(a.date_key),'YYYYMMDD') <= coalesce(store_closed_date,'2099-12-31')
    and to_date(to_varchar(a.date_key),'YYYYMMDD') >= coalesce(store_opened_date,'1999-12-31')

    -- only looks for comp records (as non comp are not really needed/used)
    and (coalesce(ty_comp_ind,'') in ('C','S') or coalesce(ly_comp_ind,'') in ('C','S'))

    -- only up through the current year
    and a.date_key <= (Select max(date_key) from {{ref('ref_date')}} 
                     where fisc_year_num = (select fisc_year_num from {{ref('ref_date')}} 
                                            where calendar_date = current_date))

{% endset %}




{{ 
    audit_helper.compare_queries(
        a_query = old_comp,
        b_query = new_comp,
        primary_key = "pk",
        summarize = true
    )
}}  





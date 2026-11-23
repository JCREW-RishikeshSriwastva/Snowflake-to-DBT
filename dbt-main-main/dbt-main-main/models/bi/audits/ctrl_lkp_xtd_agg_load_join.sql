

-- this control compares current production EDWPRD.DATA.LKP_DYN_XTD_DATE to the lkp_xtd_date dbt model
-- any measures that in the production table and not in the dbt model are commented out

-- note:  to get the detailed rows that are not aligned, take the snowflake query generated from this model
--        and replace: select * from final
--               with: select * from all_records where in_a = false or in_b = false order by 1



{% set old_xtd %}
    
    select
        {{ dbt_utils.generate_surrogate_key(['as_of_date','year_mode','xtd_name_date','load_into_date_key','date_key']) }} AS pk,
        *
    
    from edwprd.xfrm.lkp_agg_xtd_load_join

{% endset %}



{% set new_xtd %}

    select 
        {{ dbt_utils.generate_surrogate_key(['as_of_date','year_mode','xtd_name_date','load_into_date_key','date_key']) }} AS pk,
        *
    
    from {{ref('lkp_xtd_agg_load_join')}}

{% endset %}




{{ 
    audit_helper.compare_queries(
        a_query = old_xtd,
        b_query = new_xtd,
        primary_key = "pk",
        summarize = true
    )
}}  





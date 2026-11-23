

-- this control compares current production EDWPRD.DATA.LKP_DYN_XTD_DATE to the lkp_xtd_date dbt model
-- any measures that in the production table and not in the dbt model are commented out

-- note:  to get the detailed rows that are not aligned, take the snowflake query generated from this model
--        and replace: select * from final
--               with: select * from all_records where in_a = false or in_b = false order by 1


{% set old_xtd %}
    
    select
        {{ dbt_utils.generate_surrogate_key(['type','as_of_date','xtd_name_date','xtd_date_key','date_key']) }} AS pk,
        *
        -- currently excluding the sort columns, as they are inaccurate in edwprd
        exclude (xtd_name_sort,xtd_name_date_sort)
    
    from edwprd.data.lkp_dyn_xtd_date

{% endset %}



{% set new_xtd %}

    select 
        {{ dbt_utils.generate_surrogate_key(['type','as_of_date','xtd_name_date','xtd_date_key','date_key']) }} AS pk,
        *
        -- currently excluding the sort columns, as they are inaccurate in edwprd
        exclude (xtd_name_sort,xtd_name_date_sort)
    
    from {{ref('lkp_xtd_date')}}

{% endset %}




{{ 
    audit_helper.compare_queries(
        a_query = old_xtd,
        b_query = new_xtd,
        primary_key = "pk",
        summarize = true
    )
}}  





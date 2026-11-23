{% macro create_xtd_agg_load_join_inv(year_mode,measure_type,date_key,cte_name) -%}

    select distinct 
    as_of_date_text,
    '{{ year_mode }}' as year_mode, 
    '{{ measure_type }}' as measure_type, 
    {{ date_key }} as date_key
    from {{ cte_name }}
    {% if measure_type == "BOP" %}
    where xtd_name_date in ('LW','WTD (LW)','MTD (LW)','QTD (LW)','STD (LW)','YTD (LW)')
    {% else %}
    where xtd_name_date = 'LW'
    {% endif %}  

{% endmacro %}
    
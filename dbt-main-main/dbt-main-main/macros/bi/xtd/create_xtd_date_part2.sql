{% macro create_xtd_date_part2(cte_name,xtd_name,is_base,is_weekly) -%}

    inner join {{ cte_name }} x
    on x.as_of_date = d.calendar_date
    and x.xtd_name = '{{ xtd_name }}'
    {% if is_base %}
    and x.type = 'DATE'
    
    where d.calendar_date < to_date(convert_timezone('America/New_York',CURRENT_TIMESTAMP))

    {% endif %}    
 
    {% if is_weekly %}
    and d.day_of_week = 7 
    {% endif %}

{% endmacro %}
    
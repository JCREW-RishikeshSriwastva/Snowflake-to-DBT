{% macro create_xtd_type(cte_name,xtd_name,sort,is_weekly) -%}

    select
        'DATE' as type,
        '{{ xtd_name }}' as xtd_name,
        calendar_date as as_of_date,
        date_part(month,calendar_date) || '/' || date_part(day,calendar_date) || '/' || date_part(year,calendar_date) as as_of_date_text,
        date_counter * -1 as as_of_date_sort, 
        {{ sort }} as xtd_name_sort, 
        '{{ xtd_name }} (' || as_of_date_text || ')' as xtd_name_date, 
        (as_of_date_sort * 100) + xtd_name_sort as xtd_name_date_sort, 
        'N' as basic_xtd 
    
    from {{ cte_name }}
    
    where calendar_date < to_date(convert_timezone('America/New_York',current_timestamp))

    {% if is_weekly %}
    and day_of_week = 7 
    {% endif %}

{% endmacro %}
    
    

    
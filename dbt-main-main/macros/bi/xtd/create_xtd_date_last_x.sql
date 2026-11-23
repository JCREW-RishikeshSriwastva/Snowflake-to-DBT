{% macro create_xtd_date_last_x(date_cte_name,xtd_type_cte_name,xtd_name,num_days_back) -%}

    select
        x.type,
        x.as_of_date,
        x.as_of_date_text,
        x.as_of_date_sort,
        x.xtd_name,
        x.xtd_name_sort,
        x.xtd_name_date,
        x.xtd_name_date_sort, 
        x.basic_xtd,
        d.date_key as xtd_date_key,  -- this is the date of the xtd item
        d2.date_key as date_key      -- these are all the dates that are included

    from {{ date_cte_name }} d

    cross join {{ date_cte_name }} d2

    inner join {{ xtd_type_cte_name }} x
    on x.as_of_date = d.calendar_date
    and x.xtd_name = '{{ xtd_name }}'
    and x.type = 'DATE'
    
    where d.calendar_date < to_date(convert_timezone('America/New_York',current_timestamp))
    and d2.date_counter between d.date_counter - {{ num_days_back }} and d.date_counter

{% endmacro %}
    
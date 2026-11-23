{% macro create_xtd_date_part1(cte_name,has_join) -%}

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
    d.date_key as xtd_date_key,

    {% if has_join %}
    d2.date_key as date_key
    {% else %}
    d.date_key as date_key
    {% endif %}

    from {{ cte_name }} d

    {% if has_join %}
    inner join {{ cte_name }} d2
    {% endif %}


{% endmacro %}
    
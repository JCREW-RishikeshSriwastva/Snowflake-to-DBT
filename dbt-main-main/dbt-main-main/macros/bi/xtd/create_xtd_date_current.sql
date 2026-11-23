{% macro create_xtd_date_current(date_based_cte_name,xtd_type_cte_name,as_of_date_text) -%}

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
        d.date_key as date_key

    from {{ date_based_cte_name }} d

    inner join {{ xtd_type_cte_name }} x
    on x.as_of_date = d.as_of_date
    and x.xtd_name = d.xtd_name

    where x.as_of_date_text = '{{ as_of_date_text }}'

{% endmacro %}
    
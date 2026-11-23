{% macro create_xtd_agg_load_join(year_mode,to_xtd_name_date,xtd_date_key,date_key,cte_name,xtd_name,other_xtd_name,date_compare_field,is_not_null,skip_53,eow) -%}

    select
        a.as_of_date,
        a.as_of_date_text, 
        '{{ year_mode }}' as year_mode,
        {% if to_xtd_name_date %}
        '{{ to_xtd_name_date }}' as xtd_name_date,
        {% else %}
        a.xtd_name_date as xtd_name_date,
        {% endif %}
        a.{{ xtd_date_key }} as load_into_date_key,
        a.{{ date_key }} as date_key

    from {{ cte_name }} a
    left outer join (select distinct as_of_date_text,{{ date_compare_field }}
                       from {{ cte_name }} 
                      where xtd_name_date = '{{ other_xtd_name }}') b

    on a.as_of_date_text = b.as_of_date_text
    and a.{{ date_key }} = b.{{ date_compare_field }}

    {% if skip_53 %}
    -- find the fiscal week of the TY date key
    left outer join dates d
    on a.date_key = d.date_key 
    {% endif %}

    -- get all dates for this xtd
    where a.xtd_name_date = '{{ xtd_name }}'

    {% if eow %}
    and a.ly_date_key_uns {{ eow }} min_ly_xtd_date_uns_eow
    {% endif %}

    {% if is_not_null %}
    -- where found in the other xtd's dates
    and b.{{ date_compare_field }} is not null
    {% else %}
    -- where not found in the other xtd's dates
    and b.{{ date_compare_field }} is null
    {% endif %}


    {% if skip_53 %}
    -- where its not Week 53 (as there is no dates for LY)
    and d.fisc_week_num != 53
    {% endif %}

{% endmacro %}
    
{% macro create_xtd_agg_load_join_shift(table_prefix,year_mode,xtd_name_date,load_into_date_key,cte_name,LLY_Week_01,from_xtd_name_date,operator1,field2,field3,operator2,field4) -%}


    select
        {{ table_prefix }}.as_of_date,
        {{ table_prefix }}.as_of_date_text, 
        '{{ year_mode }}' as year_mode,
        '{{ xtd_name_date }}' as xtd_name_date,
        {{ table_prefix }}.{{ load_into_date_key }} as load_into_date_key,
        a.ly_shft_date_key as date_key

    from {{ cte_name }} a
    
    {% if xtd_name_date == "WTD (rest)" %}
    left outer join (select distinct as_of_date,as_of_date_text,min_ly_xtd_date_uns_eow,max_ly_xtd_date_key_uns_next_day
    {% else %}
    left outer join (select distinct as_of_date_text,max_ly_shft_xtd_date_key
    {% endif %}     
                    from {{ cte_name }} 
                    where xtd_name_date = 'WTD') b
    on a.as_of_date_text = b.as_of_date_text

    {% if LLY_Week_01 %}
    -- find the fiscal week of the ty date key
    left outer join dates d
    on a.as_of_date_text = to_varchar(d.calendar_date)   
    {% endif %}

    where a.xtd_name_date = '{{ from_xtd_name_date }}'

    and a.ly_shft_date_key {{ operator1 }} b.{{ field2 }}
    and a.{{ field3 }} {{ operator2 }} {{ table_prefix }}.{{ field4 }}

    {% if LLY_Week_01 %}
    -- and only for first week of the year after shift ends of an LLY year (2025, 2031)
    and d.shift_mode = 'LLY' and fisc_week_num = 1 
    {% endif %}

{% endmacro %}
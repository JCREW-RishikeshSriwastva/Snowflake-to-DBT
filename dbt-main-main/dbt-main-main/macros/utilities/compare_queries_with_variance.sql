{% macro compare_queries_with_variance(a_query, b_query, variance_columns, primary_key) %}

{% set exclude_columns = variance_columns.keys() | join(', ') %}

with a as (

    {{ a_query }}
),

b as (

    {{ b_query }}
),

a_intersect_b as (

    select * exclude ( {{ exclude_columns }} ) from a
    {{ dbt.intersect() }}
    select * exclude ( {{ exclude_columns }} ) from b

),

a_except_b as (

    select * exclude ({{ exclude_columns }}) from a
    {{ dbt.except() }}
    select * exclude ({{ exclude_columns }}) from b
),

b_except_a as (

    select * exclude ({{ exclude_columns }}) from b
    {{ dbt.except() }}
    select * exclude ({{ exclude_columns }}) from a

),
-- if statement to stop this from running? Or not necessary?
-- check to see if there are duplicates?
a_variance_b as (

-- only want the primary keys in the a_intersect_b
    select a.{{ primary_key }},
        {% for key in variance_columns.keys() %}
            a.{{ key }} as {{ key }}_a,
            b.{{ key }} as {{ key }}_b,
            COALESCE(ABS(ROUND((({{ key }}_b - {{ key }}_a) / NULLIF({{ key}}_a, 0)) * 100, 2)), 0) AS {{ key}}_difference,
        {% endfor %}
        {% for key in variance_columns.keys() %}
            {{ key }}_difference <= {{ variance_columns[key] }} {% if not loop.last %} AND {% endif %}
        {% endfor %}
            as is_accepted_variance,
    from a
    left join b
        on a.{{ primary_key }} = b.{{ primary_key }}
    left join a_intersect_b x 
        on a.{{ primary_key }} = x.{{ primary_key }}
    where b.{{ primary_key }} is not null
        and x.{{ primary_key }} is not null -- only check variance columns for records that matched w/o variance_columns

),

complete_variance_data as (

    select
        x.*,
        {% for key in variance_columns.keys() %}
            {{ key }}_a,
            {{ key }}_b,
            {{ key }}_difference,
        {% endfor %}
        is_accepted_variance
    from a_intersect_b x
    left join a_variance_b v
        on x.{{ primary_key}} = v.{{ primary_key }}
),

good_records as (

    select
        *,
        true as in_a,
        true as in_b
    from complete_variance_data
    where is_accepted_variance

),

bad_left_records as (

    select
        *,    
        true as in_a,
        false as in_b
    from complete_variance_data
    where not is_accepted_variance

    union all

    select
        *,
        {% for key in variance_columns.keys() %}
           null as {{ key }}_a,
           null as {{ key }}_b,
           null as {{ key }}_difference,
        {% endfor %}
        null as is_accepted_variance,
        true as in_a,
        false as in_b
    from b_except_a
),

bad_right_records as (

    select
        *,    
        false as in_a,
        true as in_b
    from complete_variance_data
    where not is_accepted_variance

    union all 

    select
        *,
        {% for key in variance_columns.keys() %}
           null as {{ key }}_a,
           null as {{ key }}_b,
           null as {{ key }}_difference,
        {% endfor %}
        null as is_accepted_variance,
        false as in_a,
        true as in_b
    from a_except_b

),

all_records as (

-- need to generate a format that works here
    select
        *
    from good_records
    
    union all

    select
        *
    from bad_left_records

    union all

    select
        *
    from bad_right_records

),

summary_stats as (

    select

        in_a,
        in_b,
        count(*) as count

    from all_records
    group by 1, 2

),

final as (

    select

        *,
        round(100.0 * count / sum(count) over (), 2) as percent_of_total

    from summary_stats
    order by in_a desc, in_b desc

)

select * from final 

{% endmacro %}
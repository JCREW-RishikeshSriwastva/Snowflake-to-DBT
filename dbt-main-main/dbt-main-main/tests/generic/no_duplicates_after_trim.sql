{% test no_duplicates_after_trim(model, column_name, group_by_columns=[]) %}

/*
    Fails if trimming leading/trailing whitespace from `column_name` causes two or more
    rows to collide within the same group (e.g. "47" and "47 " both existing for the
    same natural key). This protects against untrimmed store numbers silently creating
    duplicate records once whitespace is stripped downstream.
*/

with trimmed as (

    select
        trim({{ column_name }}) as trimmed_value
        {% for col in group_by_columns %}
        , {{ col }}
        {% endfor %}
    from {{ model }}
    where {{ column_name }} is not null

),

grouped as (

    select
        trimmed_value
        {% for col in group_by_columns %}
        , {{ col }}
        {% endfor %}
        , count(*) as duplicate_count
    from trimmed
    group by
        trimmed_value
        {% for col in group_by_columns %}
        , {{ col }}
        {% endfor %}
    having count(*) > 1

)

select *
from grouped

{% endtest %}

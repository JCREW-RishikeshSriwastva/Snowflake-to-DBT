{% test column_sums_are_equal(model, column_name, comparison_table, comparison_column, where_clause = null, comparison_where_clause = null) %}

with this_model  as (

    select
      1 as id,
      sum({{ column_name }}) as sum_total
    from {{ model }}

    {% if where_clause %}
       where {{ where_clause }}
    {% endif %}

    group by id

),

that_model as (
    select
      1 as id,
      sum({{ comparison_column }}) as sum_total
    from {{ comparison_table }}

    {% if comparison_where_clause %}
       where {{ comparison_where_clause }}
    {% endif %}

    group by id
),

validation_errors as (

    select *
    from this_model as this
    join that_model as that
      on this.id = that.id

    where this.sum_total != that.sum_total
)

select *
from validation_errors

{% endtest %}

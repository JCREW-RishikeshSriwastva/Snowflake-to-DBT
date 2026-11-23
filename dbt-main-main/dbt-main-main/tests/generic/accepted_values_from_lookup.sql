{% test accepted_values_from_lookup(model, column_name, lookup, col) %}

with reference as (
    select distinct {{ col }} as control_column
    from {{ lookup }}
),

validation as (

    select {{ column_name }} as test_column
    from {{ model }}

),

validation_errors as (

    select
        test_column
    from validation
    where test_column not in (select control_column from reference)

)

select *
from validation_errors

{% endtest %}

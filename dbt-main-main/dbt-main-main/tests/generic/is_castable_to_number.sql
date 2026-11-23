{% test is_castable_to_number(model, column_name) %}

/*
    Fails if any non-null value in `column_name` cannot be cast to a number.
    The column is allowed to arrive typed as VARCHAR (e.g. Fivetran's CSV-based
    type inference commonly does this) -- what matters is that every value is
    still numeric. Catches non-numeric junk (blanks, text, Excel #REF! errors)
    landing in what should be a numeric column, regardless of the column's
    declared type.
*/

select
    {{ column_name }} as invalid_value
from {{ model }}
where {{ column_name }} is not null
    and try_cast({{ column_name }} as float) is null

{% endtest %}

{# /* use offset to determin if data is human Sun = 1 or Machine Sun = 0 */ #}
{% macro day_name(day_of_week, offset=0) %}
    case {{ day_of_week }}
        when 0 + {{ offset }} then 'Sunday'
        when 1 + {{ offset }} then 'Monday'
        when 2 + {{ offset }} then 'Tuesday'
        when 3 + {{ offset }} then 'Wednesday'
        when 4 + {{ offset }} then 'Thursday'
        when 5 + {{ offset }} then 'Friday'
        when 6 + {{ offset }} then 'Saturday'
        else 'Invalid day'
    end
{% endmacro %}

{% macro abbreviate_day(day_name) %}
    case {{ day_name }}
        when 'Sunday' then 'Sun'
        when 'Monday' then 'Mon'
        when 'Tuesday' then 'Tue'
        when 'Wednesday' then 'Wed'
        when 'Thursday' then 'Thu'
        when 'Friday' then 'Fri'
        when 'Saturday' then 'Sat'
        else 'Invalid day'
    end
{% endmacro %}

{# /* use offset to determin if data is human Sun = 1 or Machine Sun = 0 */ #}
{% macro day_number(day_name, offset=0) %}
    case {{ day_name }}
        when 'Sunday' then 0 + {{ offset }}
        when 'Monday' then 1 + {{ offset }}
        when 'Tuesday' then 2 + {{ offset }}
        when 'Wednesday' then 3 + {{ offset }}
        when 'Thursday' then 4 + {{ offset }}
        when 'Friday' then 5 + {{ offset }}
        when 'Saturday' then 6 + {{ offset }}
        else -1
    end
{% endmacro %}

{% macro is_weekday(day_name) %}
    coalesce({{ day_name }} in ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'), false)
{% endmacro %}

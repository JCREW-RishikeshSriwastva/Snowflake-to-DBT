{% macro month_name(month_of_year) %}
    case {{ month_of_year }}
        when 1 then 'January'
        when 2 then 'February'
        when 3 then 'March'
        when 4 then 'April'
        when 5 then 'May'
        when 6 then 'June'
        when 7 then 'July'
        when 8 then 'August'
        when 9 then 'September'
        when 10 then 'October'
        when 11 then 'November'
        when 12 then 'December'
    end
{% endmacro %}

{% macro abbreviate_month(month_name) %}
    case {{ month_name }}
        when 'January' then 'Jan'
        when 'February' then 'Feb'
        when 'March' then 'Mar'
        when 'April' then 'Apr'
        when 'May' then 'May'
        when 'June' then 'Jun'
        when 'July' then 'Jul'
        when 'August' then 'Aug'
        when 'September' then 'Sep'
        when 'October' then 'Oct'
        when 'November' then 'Nov'
        when 'December' then 'Dec'
    end
{% endmacro %}

{% macro month_number(month_name) %}
    case {{ month_name }}
        when 'January' then 1
        when 'February' then 2
        when 'March' then 3
        when 'April' then 4
        when 'May' then 5
        when 'June' then 6
        when 'July' then 7
        when 'August' then 8
        when 'September' then 9
        when 'October' then 10
        when 'November' then 11
        when 'December' then 12
    end as month_number
{% endmacro %}

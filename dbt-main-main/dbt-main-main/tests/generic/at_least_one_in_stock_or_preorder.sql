{% test at_least_one_in_stock_or_preorder(model, column_name, value) %}

with matched as (
   select *
   from {{ model }}
   where {{ column_name }} != '{{ value }}'
)

select count(*)
from matched
having count(*) = 0

{% endtest %}
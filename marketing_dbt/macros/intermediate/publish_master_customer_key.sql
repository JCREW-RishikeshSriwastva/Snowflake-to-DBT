{% macro publish_master_customer_key(candidates, existing_relation, incremental) %}

with new_customers as (

    select s.*
    from {{ candidates }} as s
    {% if incremental %}
    where not exists (
        select 1 from {{ existing_relation }} as t
        where t.mastercustomerid = s.mastercustomerid
          and t.source = s.source
    )
    {% endif %}

)

select
    mastercustomerid,
    source,
    {% if incremental %}(select coalesce(max(customer_id), 0) from {{ existing_relation }}) + {% endif %}dense_rank() over (order by mastercustomerid, source) as customer_id
from new_customers

{% endmacro %}

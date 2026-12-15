{% macro publish_promo(candidates, existing_relation, incremental) %}

with get_new_records as (

    select messageid, promo_group
    from {{ candidates }}

    {% if incremental %}
    except

    select messageid, promo_group
    from {{ existing_relation }}
    {% endif %}

)

select
    messageid,
    promo_group,
    {% if incremental %}(select coalesce(max(id), 0) from {{ existing_relation }}) + {% endif %}rank() over (order by messageid) as id
from get_new_records

{% endmacro %}

{% macro publish_transaction_geography(candidates, existing_relation, incremental) %}

select
    c.dma,
    c.zip,
    c.state,
    c.country,
    {{ legacy_hash_key(['c.zip'], trailing='') }} as id
from {{ candidates }} as c
{% if incremental %}
left join {{ existing_relation }} as prev
    on equal_null(prev.zip, c.zip)
{% endif %}
qualify row_number() over (
    partition by c.zip
    order by
        c.channel desc
        {% if incremental %}, iff(equal_null(c.state, prev.state), 0, 1){% endif %}
) = 1

{% endmacro %}

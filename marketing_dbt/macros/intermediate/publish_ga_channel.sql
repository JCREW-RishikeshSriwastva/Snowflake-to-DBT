{% macro publish_ga_channel(candidates, existing_relation, incremental) %}

with new_records as (

    select c.*
    from {{ candidates }} as c
    {% if incremental %}
    where not exists (
        select 1 from {{ existing_relation }} as d
        where d.source = c.source
          and d.channel = c.channel
          and d.channel_type = c.channel_type
          and d.channel_sub_type = c.channel_sub_type
          and d.initiative = c.initiative
          and d.source_initiative = c.source_initiative
          and d.c_campaign = c.c_campaign
    )
    {% endif %}

)

select
    source,
    channel,
    channel_type,
    case channel_type when 'PAID' then 1 when 'FREE' then 2 end as channel_type_sort,
    channel_sub_type,
    initiative,
    source_initiative,
    c_campaign,
    {% if incremental %}(select coalesce(max(id), 0) from {{ existing_relation }}) + {% endif %}rank() over (
        order by source, channel, channel_type, channel_sub_type, initiative, source_initiative, c_campaign
    ) as id
from new_records

{% endmacro %}

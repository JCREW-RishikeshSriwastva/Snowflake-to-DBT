{% macro publish_organization_summary(candidates, existing_relation, incremental) %}

with with_previous_id as (

    select
        t.*,
        {% if incremental %}
        (select max(p.id) from {{ existing_relation }} as p where p.organizationid = t.org_id) as previous_id
        {% else %}
        null::number as previous_id
        {% endif %}
    from {{ candidates }} as t

)

select
    {% if incremental %}
    coalesce(
        t.previous_id,
        (select coalesce(max(id), 0) from {{ existing_relation }})
            + row_number() over (partition by t.previous_id is null order by t.org_id)
    ) as id,
    {% else %}
    row_number() over (order by t.org_id) as id,
    {% endif %}
    t.org_id as organizationid,
    t.brand_name,
    t.store_name,
    t.store_id_name,
    t.country,
    t.state,
    t.city,
    t.store_open_date,
    t.store_open_year,
    l.store_opened_fy,
    t.status,
    t.store_type,
    t.type,
    case t.brand_name when 'J.Crew' then 1 when 'Factory' then 2 when 'Madewell' then 3 end as brand_sort,
    case t.brand_name when 'J.Crew' then 2 when 'Factory' then 2 when 'Madewell' then 1 end as brand_mp_id,
    l.region,
    l.sub_region,
    l.district,
    l.store_opened_date,
    case when l.store_comp_indicator is null and t.status = 'CLOSED' then 'X' else l.store_comp_indicator end as store_comp_indicator,
    l.store_closed_date,
    l.store_concept,
    -- Legacy: the procedure never fills "Last Modified Date" (NULL in the table).
    null::timestamp_ntz as last_modified_date
from with_previous_id as t
left join {{ ref('int_organization_locations__standardized') }} as l
    on t.org_id = l.store_number
   and t.brand_name = l.brand

{% endmacro %}

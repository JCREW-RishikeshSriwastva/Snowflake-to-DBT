{% macro publish_organization(candidates, existing_relation, incremental) %}

select
    f.store_id,
    {% if incremental %}
    -- Legacy: existing id by store id; new stores = MAX(previous ids) + ROW_NUMBER() OVER (ORDER BY "Id") (text order).
    coalesce(
        existing.organizationid,
        (select coalesce(max(organizationid), 0) from {{ existing_relation }})
            + row_number() over (partition by existing.organizationid is null order by to_varchar(f.store_id))
    ) as organizationid,
    {% else %}
    row_number() over (order by to_varchar(f.store_id)) as organizationid,
    {% endif %}
    f.brand_name,
    f.store_name,
    f.store_id_name,
    f.country,
    f.state,
    f.city,
    f.store_open_date,
    f.store_open_year,
    f.store_opened_fy,
    f.status,
    f.store_type,
    f.store_type_id,
    f.brand_sort,
    f.brand_mp_id,
    f.region,
    f.sub_region,
    f.district,
    f.store_opened_date,
    f.store_comp_indicator,
    f.store_closed_date,
    f.store_concept,
    f.channel_type,
    f.store_comp_key,
    f.store_comp_indicator_id,
    f.brand,
    f.channel_type as actual_store_type,
    f.store_concept_id,
    f.store_comp_value,
    f.channel_id,
    f.brand_id,
    -- Legacy: the procedure never fills "Last Modified Date" (NULL in the table).
    null::timestamp_ntz as last_modified_date
from {{ candidates }} as f
{% if incremental %}
left join {{ existing_relation }} as existing
    on existing.store_id = f.store_id
{% endif %}

{% endmacro %}

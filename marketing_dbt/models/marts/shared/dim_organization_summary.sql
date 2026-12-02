{#-
    Organization summary dimension (replaces USP_POPULATE_ORGANIZATION_SUMMARY -> RPT."ORGANIZATION SUMMARY").
    Same logic as the procedure: rebuilt from the CDP organization summaries on every run; "Id" is read back from the
    previous table by ORGANIZATIONID (store id), and rows seen for the first time get MAX("Id") + ROW_NUMBER() ordered
    by ORGANIZATIONID. Rows that no longer exist in the source are dropped (post_hook). Incremental with
    full_refresh=false because the procedure reads its own previous output: seed the first run once from the legacy table.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key=['organizationid', 'brand_name'],
        full_refresh=false,
        on_schema_change='append_new_columns',
        post_hook="delete from {{ this }} where organizationid not in (select id from {{ ref('stg_cdp_jc__organizationsummary') }} union select id from {{ ref('stg_cdp_mw__organizationsummary') }})"
    )
}}

with location as (

    select distinct
        store_number,
        brand,
        region,
        sub_region,
        district,
        store_opened_date,
        store_comp_indicator,
        store_closed_date,
        store_opened_year as store_opened_fy,
        case store_concept when 'VALUE CENTER' then 'Value Center' when 'OUTLET' then 'Outlet' else '' end as store_concept
    from {{ ref('stg_edw_reference__location') }}
    where store_number not in (
        {%- for s in var('excluded_location_store_numbers') %}'{{ s }}'{% if not loop.last %}, {% endif %}{% endfor -%}
      )
      and store_number is not null

),

organizations as (

    select
        o.id as org_id,
        case when o.level1name = 'JCrew' then 'J.Crew' else o.level1name end as brand_name,
        o.level3name as store_name,
        concat(o.id, ' - ', o.level3name) as store_id_name,
        o.country,
        o.state,
        o.city,
        o.c_storeopendate::date as store_open_date,
        year(o.c_storeopendate) as store_open_year,
        o.status,
        case o.type when 'Physical' then 'Retail' when 'Digital' then 'Direct' else o.type end as store_type,
        o.type as type
    from {{ ref('stg_cdp_jc__organizationsummary') }} as o

    union all

    select
        o.id,
        o.level1name,
        o.level3name,
        concat(o.id, ' - ', o.level3name),
        o.country,
        o.state,
        o.city,
        o.c_storeopendate::date,
        year(o.c_storeopendate),
        o.status,
        case o.type when 'Physical' then 'Retail' when 'Digital' then 'Direct' else o.type end,
        o.type
    from {{ ref('stg_cdp_mw__organizationsummary') }} as o

),

with_previous_id as (

    select
        t.*,
        {% if is_incremental() %}
        (select max(p.id) from {{ this }} as p where p.organizationid = t.org_id) as previous_id
        {% else %}
        null::number as previous_id
        {% endif %}
    from organizations as t

)

select
    {% if is_incremental() %}
    coalesce(
        t.previous_id,
        (select coalesce(max(id), 0) from {{ this }})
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
left join location as l
    on t.org_id = l.store_number
   and t.brand_name = l.brand

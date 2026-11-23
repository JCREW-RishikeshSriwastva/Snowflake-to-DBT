{#-
    Store / organization dimension for both CDPs (replaces USP_POPULATE_ORGANIZATION_ADHOC -> RPT."Organization ADHOC").
    organizationid is a persisted surrogate: existing values are kept, new stores get MAX + ROW_NUMBER, exactly like
    the procedure. Incremental merge on (store_id, brand_name) with full_refresh=false; seed the first run from
    the legacy table (CLONE) to keep existing ids.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key=['store_id', 'brand_name'],
        full_refresh=false
    )
}}

-- Grain: one row per store id x brand name.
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
    where store_number is not null
      and store_number not in (
        {%- for s in var('excluded_location_store_numbers') %}'{{ s }}'{% if not loop.last %}, {% endif %}{% endfor -%}
      )

),

organizations as (

    select
        id,
        case when level1name = 'JCrew' then 'J.Crew' else level1name end as brand_name,
        level3name,
        country,
        state,
        city,
        c_storeopendate,
        status,
        type
    from {{ ref('stg_cdp_jc__organizationsummary') }}

    union all

    select
        id,
        level1name as brand_name,
        level3name,
        country,
        state,
        city,
        c_storeopendate,
        status,
        type
    from {{ ref('stg_cdp_mw__organizationsummary') }}

),

derived as (

    select
        o.id as store_id,
        o.brand_name,
        o.level3name as store_name,
        concat(o.id, ' - ', o.level3name) as store_id_name,
        o.country,
        o.state,
        o.city,
        o.c_storeopendate::date as store_open_date,
        year(o.c_storeopendate) as store_open_year,
        l.store_opened_fy,
        o.status,
        case o.type when 'Physical' then 'Retail' when 'Digital' then 'Direct' else o.type end as store_type,
        o.type as organization_type,
        case o.brand_name when 'J.Crew' then 1 when 'Factory' then 2 when 'Madewell' then 3 end as brand_sort,
        case o.brand_name when 'J.Crew' then 2 when 'Factory' then 2 when 'Madewell' then 1 end as brand_mp_id,
        l.region,
        l.sub_region,
        l.district,
        l.store_opened_date,
        iff(l.store_comp_indicator is null and o.status = 'CLOSED', 'X', l.store_comp_indicator) as store_comp_indicator,
        l.store_closed_date,
        l.store_concept,
        iff(o.type = 'Digital', 'Ecomm', 'Stores') as channel_type,
        o.brand_name as brand,
        case o.brand_name when 'J.Crew' then 1 when 'Factory' then 2 when 'Madewell' then 3 end as brand_id
    from organizations as o
    left join location as l
        on l.store_number = o.id
       and l.brand = o.brand_name

),

final as (

    select
        d.*,
        -- NOTE legacy difference: legacy computed the comp key / value from the raw location indicator (so the
        -- closed-store 'X' override never reached them) and "Channel Id" from the raw TYPE (Physical/Digital),
        -- which never equals 'Stores'/'Ecomm' so every row got 3. Both now use the derived values (design D09).
        case store_comp_indicator when 'C' then 1 when 'N' then 2 when 'X' then 3 when 'O' then 4 else 0 end as store_comp_key,
        case store_comp_indicator
            when 'C' then 'Comp Store' when 'N' then 'NSO''s' when 'X' then 'Closed Store' when 'O' then 'Upcoming Store'
        end as store_comp_value,
        case store_concept when 'Value Center' then 1 when 'Outlet' then 2 else 3 end as store_concept_id,
        case channel_type when 'Stores' then 1 when 'Ecomm' then 2 else 3 end as channel_id
    from derived as d

)

select
    f.store_id,
    {% if is_incremental() %}
    coalesce(
        existing.organizationid,
        (select coalesce(max(organizationid), 0) from {{ this }})
            + row_number() over (partition by existing.organizationid is null order by f.store_id, f.brand_name)
    ) as organizationid,
    {% else %}
    row_number() over (order by f.store_id, f.brand_name) as organizationid,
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
    f.organization_type,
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
    f.brand,
    f.channel_type as actual_store_type,
    f.store_concept_id,
    f.store_comp_value,
    f.channel_id,
    f.brand_id,
    current_timestamp() as last_modified_date
from final as f
{% if is_incremental() %}
left join {{ this }} as existing
    on existing.store_id = f.store_id
   and existing.brand_name = f.brand_name
{% endif %}

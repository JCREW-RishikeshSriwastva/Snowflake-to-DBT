{{ config(materialized='ephemeral') }}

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

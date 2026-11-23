-- GA4 session geography dimension (replaces the "Dim Geographic" statement of USP_POPULATE_GA4 -> rpt."Dim Geographic").
-- Grain: one row per id (ga4_geo_key). NULL and '' give the same key and are shown as '(not set)' (design D43).
-- NOTE legacy difference: key is the separator-safe multi-argument HASH (ga4_geo_key, design D42).
with sessions as (

    select distinct
        coalesce(nullif(geo_city, ''), '(not set)') as city,
        coalesce(nullif(geo_metro, ''), '(not set)') as metro,
        coalesce(nullif(geo_region, ''), '(not set)') as region,
        coalesce(nullif(geo_country, ''), '(not set)') as country,
        coalesce(nullif(geo_continent, ''), '(not set)') as continent,
        {{ ga4_geo_key() }} as id
    from {{ ref('stg_ga4__dim_session_jc') }}

)

select id, city, metro, region, country, continent
from sessions
qualify row_number() over (partition by id order by city, metro, region, country, continent) = 1

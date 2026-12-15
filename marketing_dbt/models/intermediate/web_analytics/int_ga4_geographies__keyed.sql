{{ config(materialized='ephemeral') }}

-- GA4 session geography dimension (replaces the "Dim Geographic" statement of USP_POPULATE_GA4 -> rpt."Dim Geographic").
-- Grain: one row per id (ga4_geo_key). Labels are the raw GA4 values, as in legacy.
-- Key follows the deployed procedure: HASH of the five labels concatenated without a separator (ga4_geo_key).
with sessions as (

    select distinct
        geo_city as city,
        geo_metro as metro,
        geo_region as region,
        geo_country as country,
        geo_continent as continent,
        {{ ga4_geo_key() }} as id
    from {{ ref('stg_ga4__dim_session_jc') }}

)

select id, city, metro, region, country, continent
from sessions
qualify row_number() over (partition by id order by city, metro, region, country, continent) = 1

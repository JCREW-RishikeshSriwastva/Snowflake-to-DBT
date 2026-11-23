-- GA4 device type / platform dimension (replaces the "Dim Device" statement of USP_POPULATE_GA4 -> rpt."Dim Device").
-- Grain: one row per id (ga4_device_key; NULL and '' share a key, design D43).
with sessions as (

    select distinct
        coalesce(nullif(device, ''), '(not set)') as device_type,
        {{ ga4_platform() }} as platform,
        {{ ga4_device_key() }} as id
    from {{ ref('stg_ga4__dim_session_jc') }}

)

select id, device_type, platform
from sessions
qualify row_number() over (partition by id order by device_type, platform) = 1

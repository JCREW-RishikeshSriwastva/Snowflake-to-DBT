-- GA4 sessions with their geography / channel / device keys and calendar date key (session CTEs in GA4.sql
-- and session_trans in Adhoc_Transaction.sql). Grain: one row per session_key.
select
    {{ ga4_geo_key('s.') }} as geo_id,
    {{ ga4_channel_key('s.') }} as channel_id,
    {{ ga4_device_key('s.') }} as device_id,
    c.id as session_date_id,
    s.session_key,
    s.session_date,
    s.session_start,
    s.session_end,
    s.is_engaged_session,
    s.is_app,
    s.geo_city,
    s.geo_metro,
    s.geo_region,
    s.geo_country,
    s.geo_continent,
    s.device,
    s.session_source,
    s.session_medium,
    s.marketing_channel_source
from {{ ref('stg_ga4__dim_session_jc') }} as s
inner join {{ ref('int_calendar__enriched') }} as c
    on c.date = s.session_date

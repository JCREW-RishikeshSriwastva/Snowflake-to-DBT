-- GA4 session source / medium / last-touch channel dimension (replaces the "Dim Channel" statement of USP_POPULATE_GA4
-- -> rpt."Dim Channel"). Grain: one row per id (ga4_channel_key; NULL and '' share a key, design D43).
with sessions as (

    select distinct
        coalesce(nullif(session_source, ''), '(not set)') as session_source,
        coalesce(nullif(session_medium, ''), '(not set)') as session_medium,
        coalesce(nullif(marketing_channel_source, ''), '(not set)') as session_last_touch_channel,
        {{ ga4_channel_key() }} as id
    from {{ ref('stg_ga4__dim_session_jc') }}

)

select id, session_source, session_medium, session_last_touch_channel
from sessions
qualify row_number() over (partition by id order by session_source, session_medium, session_last_touch_channel) = 1

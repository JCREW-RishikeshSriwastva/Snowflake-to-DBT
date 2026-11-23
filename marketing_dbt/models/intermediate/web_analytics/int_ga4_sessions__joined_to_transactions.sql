-- One GA4 session per J.Crew transaction (CTE session_trans in Adhoc_Transaction.sql). Grain: one row per transaction_id.
select
    s.geo_id,
    s.channel_id,
    s.device_id,
    s.session_key,
    s.session_date,
    t.transaction_id
from {{ ref('int_ga4_sessions__keyed') }} as s
inner join {{ ref('stg_ga4__fact_item_transaction_jc') }} as t
    on t.session_key = s.session_key
where t.transaction_id is not null
-- NOTE legacy difference: legacy ordered by transaction_id only (non-deterministic pick); earliest session wins (design D35).
qualify row_number() over (partition by t.transaction_id order by s.session_date, s.session_key) = 1

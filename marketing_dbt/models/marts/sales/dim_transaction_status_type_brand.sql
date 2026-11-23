-- Brand-split status type dimension (new, design D20). Resolves fct_transaction__jc.hash_key_status_type
-- (JCFA / J.Crew / Factory status) and fct_transaction__mw.hashkey_statustype_mw, which had no legacy dimension
-- (the MW procedure's return message names RPT."Transaction - Status_Type MW" but never creates it).
-- Grain: one row per hash_key_status_type.
with jc as (

    select distinct
        t.c_statustype as jcfa_status,
        iff(o.level1code = 'JC', t.c_statustypebrand, null) as jc_status,
        iff(o.level1code = 'FA', t.c_statustypebrand, null) as fa_status
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    left join {{ ref('stg_cdp_jc__organizationsummary') }} as o
        on o.id = t.organizationid

),

mw as (

    select distinct t.c_statustype as mw_status
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t

)

select
    {{ legacy_hash_key(['jcfa_status', 'jc_status', 'fa_status']) }} as hash_key_status_type,
    'JCFA' as brand_group,
    jcfa_status,
    jc_status,
    fa_status,
    null as mw_status
from jc

union all

select
    {{ legacy_hash_key(["'MW'", 'mw_status']) }},
    'MW',
    null,
    null,
    null,
    mw_status
from mw

{{ config(materialized='ephemeral') }}

-- J.Crew / Factory status type dimension (replaces USP_POPULATE_TRANSACTION_STATUS_TYPE_ADHOC -> RPT."Transaction - Status_Type").
-- Same logic as the procedure: J.Crew / Factory transactions joined (inner) to the organization summary, from 2021 on.
-- Grain: one row per distinct (jcfa_status, jc_status, fa_status).
select distinct
    {{ legacy_hash_key(['t.c_statustype', "iff(o.level1code = 'JC', t.c_statustypebrand, null)", "iff(o.level1code = 'FA', t.c_statustypebrand, null)"]) }} as hash_key_status_type,
    t.c_statustype as jcfa_status,
    iff(o.level1code = 'JC', t.c_statustypebrand, null) as jc_status,
    iff(o.level1code = 'FA', t.c_statustypebrand, null) as fa_status
from {{ ref('stg_cdp_jc__transactionsummary') }} as t
inner join {{ ref('stg_cdp_jc__organizationsummary') }} as o
    on t.organizationid = o.id
where year(t.transactiondate) >= {{ var('junk_dimension_start_fiscal_year') }}

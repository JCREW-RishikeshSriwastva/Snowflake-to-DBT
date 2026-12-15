{{ config(materialized='ephemeral') }}

-- Customer status type junk dimension (replaces USP_POPULATE_TRANSACTION_STATUS_TYPE_FINAL_ADHOC ->
-- RPT."Transaction - Status Type Final"). MW uses C_STATUSTYPE*, J.Crew/Factory the brand-level C_STATUSTYPEBRAND*.
-- Grain: one row per hashkey_statustype.
with statuses as (

    select distinct
        t.c_statustype as status_type,
        t.c_statustypefm as status_type_fiscal_month,
        t.c_statustypefq as status_type_fiscal_quarter,
        t.c_statustypefy as status_type_fiscal_year
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t
    where year(t.transactiondate) >= {{ var('junk_dimension_start_fiscal_year') }}

    union

    select distinct
        t.c_statustypebrand,
        t.c_statustypebrandfm,
        t.c_statustypebrandfq,
        t.c_statustypebrandfy
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    where year(t.transactiondate) >= {{ var('junk_dimension_start_fiscal_year') }}

)

select
    status_type,
    status_type_fiscal_month,
    status_type_fiscal_quarter,
    status_type_fiscal_year,
    {{ legacy_hash_key(['status_type', 'status_type_fiscal_month', 'status_type_fiscal_quarter', 'status_type_fiscal_year']) }} as hashkey_statustype
from statuses

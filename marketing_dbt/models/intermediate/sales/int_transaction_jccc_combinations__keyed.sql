{{ config(materialized='ephemeral') }}

-- J.Crew credit card (PLCC / co-brand) tender junk dimension (replaces USP_POPULATE_TRANSACTION_JCC_ADHOC ->
-- RPT."Transaction - JCC Adhoc"). Madewell has no JCCC columns and gets one static row.
-- NOTE: the deployed table is written by USP_POPULATE_TRANSACTION_JCC_ADHOC (Aug 2026). The older
-- USP_POPULATE_TRANSACTION_JCCC_ADHOC in the repo tested the flags against 'Y' and has no sort columns; the source
-- flags are numeric codes (PLCC 1 / 2 / 3, co-brand 0 / 1), so only this version produces the live values.
-- Grain: one row per hashkey_jcc.
with jc as (

    select distinct t.c_cobrandflag, t.c_plccflag
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    inner join {{ ref('int_calendar__enriched') }} as c
        on c.date = to_date(t.transactiontimestamp)
    where c.fiscal_year >= {{ var('junk_dimension_start_fiscal_year') }}

),

classified as (

    select
        c_cobrandflag,
        c_plccflag,
        -- PLCC codes 1 and 3 and co-brand code 1 mean the transaction was paid with the card.
        c_plccflag in (1, 3) as is_plcc,
        c_cobrandflag = 1 as is_cobrand
    from jc

)

select
    {{ legacy_hash_key(["''", "''"], trailing='|') }} as hashkey_jcc,
    null as cobrand_flag,
    null as plcc_code,
    'No' as jccc_flag,
    'None' as jccc_card_type,
    4 as jccc_card_type_sort,
    2 as jccc_flag_sort

union

select
    {{ legacy_hash_key(['c_cobrandflag', 'c_plccflag']) }} as hashkey_jcc,
    c_cobrandflag as cobrand_flag,
    c_plccflag as plcc_code,
    iff(is_plcc or is_cobrand, 'Yes', 'No') as jccc_flag,
    case
        when is_plcc and is_cobrand then 'PLCC & Co-brand'
        when is_plcc then 'PLCC'
        when is_cobrand then 'Co-brand'
        else 'None'
    end as jccc_card_type,
    case
        when is_plcc and is_cobrand then 3
        when is_plcc then 1
        when is_cobrand then 2
        else 4
    end as jccc_card_type_sort,
    iff(is_plcc or is_cobrand, 1, 2) as jccc_flag_sort
from classified

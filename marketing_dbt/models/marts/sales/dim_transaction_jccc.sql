-- J.Crew credit card (PLCC / co-brand) tender junk dimension (replaces USP_POPULATE_TRANSACTION_JCCC_ADHOC ->
-- RPT."Transaction - JCC Adhoc"). Madewell has no JCCC columns and gets one static row.
-- Grain: one row per hashkey_jcc.
with jc as (

    select distinct t.c_cobrandflag, t.c_plccflag
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    inner join {{ ref('int_calendar__enriched') }} as c
        on c.date = to_date(t.transactiontimestamp)
    where c.fiscal_year >= {{ var('junk_dimension_start_fiscal_year') }}

)

select
    {{ legacy_hash_key(["''", "''"], trailing='|') }} as hashkey_jcc,
    null as cobrand_flag,
    null as plcc_code,
    'No' as jccc_flag,
    'None' as jccc_card_type

union

select
    {{ legacy_hash_key(['c_cobrandflag', 'c_plccflag']) }} as hashkey_jcc,
    c_cobrandflag as cobrand_flag,
    c_plccflag as plcc_code,
    iff(c_plccflag = 'Y' or c_cobrandflag = 'Y', 'Yes', 'No') as jccc_flag,
    case
        when c_plccflag = 'Y' and c_cobrandflag = 'Y' then 'PLCC & Co-brand'
        when c_plccflag = 'Y' then 'PLCC'
        when c_cobrandflag = 'Y' then 'Co-brand'
        else 'None'
    end as jccc_card_type
from jc

{{ config(materialized='ephemeral') }}

-- Grain: one row per (messageid, promo group); messageid is NULL for transactions without a promo message, as in the procedure.
with windows as (

    select * from {{ ref('int_calendar__fiscal_windows') }}

),

calendar as (

    select id, date, fiscal_year from {{ ref('int_calendar__enriched') }}

),

all_messageid as (

    select distinct tim.messageid
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t
    left join {{ ref('stg_cdp_mw__transactionitemmessagexref') }} as tim
        on t.sourcetransactionitemnumber = tim.sourcetransactionitemnumber
    left join {{ ref('stg_cdp_mw__customersummary') }} as cs
        on t.mastercustomerid = cs.mastercustomerid
    left join calendar as ts
        on date(t.transactiondate) = date(ts.date)
    where to_date(t.transactiontimestamp) >= (select rolling_start_date from windows)
      and t.subtype in ('Demand', 'Shipped')
      and cs.buyeridentification = 'Identified'

    union

    select distinct tim.messageid
    from {{ source('ds_dev_archive', 'transactionsummary_mw_20240308') }} as t
    left join {{ ref('stg_cdp_mw__transactionitemmessagexref') }} as tim
        on t.sourcetransactionitemnumber = tim.sourcetransactionitemnumber
    left join {{ ref('stg_cdp_mw__customersummary') }} as cs
        on t.mastercustomerid = cs.mastercustomerid
    left join calendar as ts
        on date(t.transactiondate) = date(ts.date)
    where ts.fiscal_year = 2023
      and t.subtype in ('Demand', 'Shipped')
      and cs.buyeridentification = 'Identified'

    union

    select distinct tim.messageid
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    left join {{ ref('stg_cdp_jc__transactionitemmessagexref') }} as tim
        on t.sourcetransactionitemnumber = tim.sourcetransactionitemnumber
    left join {{ ref('stg_cdp_jc__customersummary') }} as cs
        on t.mastercustomerid = cs.mastercustomerid
    left join calendar as ts
        on date(t.transactiondate) = date(ts.date)
    where to_date(t.transactiontimestamp) >= (select rolling_start_date from windows)
      and t.subtype in ('Demand', 'Shipped')
      and cs.buyeridentification = 'Identified'

    union

    select distinct tim.messageid
    from {{ source('ds_dev_archive', 'transactionsummary_jc_20240308') }} as t
    left join {{ ref('stg_cdp_jc__transactionitemmessagexref') }} as tim
        on t.sourcetransactionitemnumber = tim.sourcetransactionitemnumber
    left join {{ ref('stg_cdp_jc__customersummary') }} as cs
        on t.mastercustomerid = cs.mastercustomerid
    left join calendar as ts
        on date(t.transactiondate) = date(ts.date)
    where ts.fiscal_year = 2023
      and t.subtype in ('Demand', 'Shipped')
      and cs.buyeridentification = 'Identified'

),

transformed_data as (

    select distinct
        messageid,
        case
            when messageid like '%-%' then split_part(messageid, '-', 1) || '-'
            else messageid
        end as promo_group
    from all_messageid

)

select *
from transformed_data

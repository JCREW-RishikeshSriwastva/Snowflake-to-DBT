{#-
    Promo message dimension (replaces USP_POPULATE_PROMO_DIMENSION -> RPT."DIM PROMO"). Same logic as the procedure:
    message ids of Identified Demand / Shipped transactions from the first day of fiscal year (current FY - 2) of both
    CDPs plus the FY2023 archive tables; only (messageid, promo group) pairs not already in the table are added, with
    id = MAX(existing id) + RANK() OVER (ORDER BY messageid). Existing ids never change, so the model reads its own
    previous output: incremental append with full_refresh=false; seed the first run once from the legacy table.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false
    )
}}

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

),

get_new_records as (

    select messageid, promo_group
    from transformed_data

    {% if is_incremental() %}
    except

    select messageid, promo_group
    from {{ this }}
    {% endif %}

)

select
    messageid,
    promo_group,
    {% if is_incremental() %}(select coalesce(max(id), 0) from {{ this }}) + {% endif %}rank() over (order by messageid) as id
from get_new_records

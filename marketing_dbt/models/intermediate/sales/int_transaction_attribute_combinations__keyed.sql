{{ config(materialized='ephemeral') }}

-- Transaction attribute junk dimension, both CDPs (replaces USP_POPULATE_TRANSACTION_ATTRIBUTES_ADHOC ->
-- RPT."Transaction - Attributes  Adhoc"). Grain: one row per hashkey_transaction_attributes.
with attributes as (

    -- Madewell
    select distinct t.subtype, t.c_directreturnstore, t.c_devicetype
    from {{ ref('stg_cdp_mw__transactionsummary') }} as t
    where year(t.transactiondate) >= {{ var('junk_dimension_start_fiscal_year') }}

    union

    -- J.Crew / Factory
    select distinct t.subtype, t.c_directreturnstore, t.c_devicetype
    from {{ ref('stg_cdp_jc__transactionsummary') }} as t
    inner join {{ ref('int_calendar__enriched') }} as c
        on c.date = to_date(t.transactiontimestamp)
    where c.fiscal_year >= {{ var('junk_dimension_start_fiscal_year') }}

)

select distinct
    {{ legacy_hash_key(['subtype', 'c_directreturnstore', 'c_devicetype']) }} as hashkey_transaction_attributes,
    subtype as transaction_line_sub_type,
    c_directreturnstore as direct_return_store,
    case c_devicetype
        when 'APP' then 'App'
        when 'CALL' then 'Call Center'
        when 'MBL' then 'Mobile Web'
        when 'RTL' then 'Single Swipe'
        when 'SWP' then 'Single Swipe'
        when 'WEB' then 'Desktop Web'
    end as device_type
from attributes

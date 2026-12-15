{{ config(materialized='ephemeral') }}

-- Grain: one row per (source, channel, channel type, sub type, initiative, source initiative, campaign).
with windows as (

    select * from {{ ref('int_calendar__fiscal_windows') }}

),

calendar as (

    select id, date from {{ ref('int_calendar__enriched') }}

),

channel_inputs as (

    {%- for b in ['mw', 'jc'] %}
    select distinct
        t.c_devicetype,
        t.c_lasttouchchannel,
        t.c_source,
        t.c_initiative,
        t.c_campaign,
        c.id as date_id
    from {{ ref('stg_cdp_' ~ b ~ '__transactionsummary') }} as t
    inner join {{ ref('stg_cdp_' ~ b ~ '__customersummary') }} as cs
        on cs.mastercustomerid = t.mastercustomerid
    inner join calendar as c
        on c.date = date(t.transactiondate)
    cross join windows as w
    where to_date(t.transactiontimestamp) >= w.rolling_start_date
      and t.subtype in ('Demand', 'Shipped')
      and cs.buyeridentification = 'Identified'
    {% if not loop.last %}union{% endif %}
    {%- endfor %}

),

classified as (

    select distinct
        mkt_source as source,
        mkt_channel as channel,
        mkt_channel_type as channel_type,
        mkt_channel_sub_type as channel_sub_type,
        mkt_initiative as initiative,
        mkt_source_initiative as source_initiative,
        mkt_campaign as c_campaign
    from (
        select {{ classify_marketing_channel('date_id') }}
        from channel_inputs
    )

)

select *
from classified

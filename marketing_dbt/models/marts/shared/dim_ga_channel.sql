{#-
    Marketing channel dimension (replaces USP_POPULATE_GA_CHANNEL -> RPT."GA CHANNEL"). Append-only: new attribute
    combinations get MAX(id) + RANK, existing ids never change (full_refresh=false). Seed the first run from the legacy
    table (CLONE); FY2023 archive tables are not read (their combinations are in the cloned history).
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false
    )
}}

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

),

new_records as (

    select c.*
    from classified as c
    {% if is_incremental() %}
    where not exists (
        select 1 from {{ this }} as d
        where d.source = c.source
          and d.channel = c.channel
          and d.channel_type = c.channel_type
          and d.channel_sub_type = c.channel_sub_type
          and d.initiative = c.initiative
          and d.source_initiative = c.source_initiative
          and d.c_campaign = c.c_campaign
    )
    {% endif %}

)

select
    source,
    channel,
    channel_type,
    case channel_type when 'PAID' then 1 when 'FREE' then 2 end as channel_type_sort,
    channel_sub_type,
    initiative,
    source_initiative,
    c_campaign,
    {% if is_incremental() %}(select coalesce(max(id), 0) from {{ this }}) + {% endif %}rank() over (
        order by source, channel, channel_type, channel_sub_type, initiative, source_initiative, c_campaign
    ) as id
from new_records

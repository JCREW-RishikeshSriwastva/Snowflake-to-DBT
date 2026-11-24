{#-
    Promo message dimension (replaces USP_POPULATE_PROMO_DIMENSION -> RPT."DIM PROMO"). Append-only: new message ids get
    MAX(id) + RANK, existing ids never change (full_refresh=false). Seed the first run from the legacy table (CLONE);
    the FY2023 archive tables (DS_DEV.PUBLIC.TRANSACTIONSUMMARY_*_20240308) are not read: their messages are already
    in the cloned history.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false
    )
}}

-- Grain: one row per messageid. id = 0 is the unknown member used by the facts for lines without a promo match.
with windows as (

    select * from {{ ref('int_calendar__fiscal_windows') }}

),

calendar as (

    select id, date from {{ ref('int_calendar__enriched') }}

),

messages as (

    {%- for b in ['mw', 'jc'] %}
    select distinct m.messageid
    from {{ ref('stg_cdp_' ~ b ~ '__transactionsummary') }} as t
    inner join {{ ref('stg_cdp_' ~ b ~ '__transactionitemmessagexref') }} as m
        on m.sourcetransactionitemnumber = t.sourcetransactionitemnumber
    inner join {{ ref('stg_cdp_' ~ b ~ '__customersummary') }} as cs
        on cs.mastercustomerid = t.mastercustomerid
    inner join calendar as c
        on c.date = to_date(t.transactiontimestamp)
    cross join windows as w
    where c.id >= w.rolling_start_date_id
      and t.subtype in ('Demand', 'Shipped')
      and cs.buyeridentification = 'Identified'
      and m.messageid is not null
    {% if not loop.last %}union{% endif %}
    {%- endfor %}

),

transformed as (

    select distinct
        messageid,
        iff(messageid like '%-%', split_part(messageid, '-', 1) || '-', messageid) as promo_group
    from messages

    {% if not is_incremental() %}
    union all
    -- NOTE legacy difference: unknown member (design D16) so facts can use COALESCE(promo id, 0).
    select null as messageid, 'Unknown' as promo_group
    {% endif %}

),

new_records as (

    select t.*
    from transformed as t
    {% if is_incremental() %}
    where not exists (
        select 1 from {{ this }} as d
        where d.messageid = t.messageid
          and d.promo_group = t.promo_group
    )
    {% endif %}

)

select
    messageid,
    promo_group,
    {% if is_incremental() %}
    (select coalesce(max(id), 0) from {{ this }}) + rank() over (order by messageid) as id
    {% else %}
    iff(messageid is null, 0, rank() over (order by messageid nulls first) - 1) as id
    {% endif %}
from new_records

{% if is_incremental() %}
-- The facts map lines without a promo to id 0, so the unknown member must exist even when this table was seeded from
-- the legacy RPT."DIM PROMO" (which has none). Added once; nothing is added when id 0 is already present.
union all
select null as messageid, 'Unknown' as promo_group, 0 as id
where not exists (select 1 from {{ this }} where id = 0)
{% endif %}

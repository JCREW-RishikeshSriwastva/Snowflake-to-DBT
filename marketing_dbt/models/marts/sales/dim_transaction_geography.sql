-- Transaction geography (ZIP -> DMA) dimension, both CDPs (replaces USP_POPULATE_TRANSACTION_GEOGRAPHY_ADHOC ->
-- rpt."Transaction - Geography Adhoc"): US billing-address ZIPs (Digital) and physical store ZIPs (Physical).
-- Grain: one row per ZIP (id = hash of ZIP; physical store row wins when a ZIP appears in both).
-- NOTE legacy difference: the procedure keeps one row per ZIP but orders only by channel, so when a ZIP appears with
-- several states in the address data (about 1,000 ZIPs) the state it keeps is arbitrary and changes between runs
-- (488 ZIPs differed from the live table at validation time). Here the most frequent state wins, then the
-- alphabetically first, so the result is the same on every run. DMA, country and id are unaffected.
with zip_dma as (

    select * from {{ ref('stg_ds_dev_joan__zip_dma_cell') }}

),

digital as (

    select
        dma,
        zip,
        state,
        country,
        'Digital' as channel,
        count(*) as address_count
    from (
        {%- for b in ['jc', 'mw'] %}
        select
            z.dma,
            iff(a.country = 'US', a.zip, null) as zip,
            iff(a.country = 'US', a.state, null) as state,
            a.country
        from {{ ref('stg_cdp_' ~ b ~ '__address') }} as a
        inner join zip_dma as z
            on z.zip = iff(a.country = 'US', a.zip, null)
        {% if not loop.last %}union all{% endif %}
        {%- endfor %}
    )
    group by dma, zip, state, country

),

physical as (

    {%- for b in ['jc', 'mw'] %}
    select distinct
        z.dma,
        z.zip,
        o.state,
        o.country,
        'Physical' as channel,
        0 as address_count
    from zip_dma as z
    inner join {{ ref('stg_cdp_' ~ b ~ '__organizationsummary') }} as o
        on o.zip = z.zip
       and o.type = 'Physical'
    {% if not loop.last %}union{% endif %}
    {%- endfor %}

),

geographies as (

    select * from digital
    union all
    select * from physical
    union all
    -- Member for transactions without a ZIP.
    select null, null, null, null, null, 0

)

select
    dma,
    zip,
    state,
    country,
    {{ legacy_hash_key(['zip'], trailing='') }} as id
from geographies
qualify row_number() over (partition by zip order by channel desc, address_count desc, state) = 1

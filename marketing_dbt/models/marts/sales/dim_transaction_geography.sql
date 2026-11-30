-- Transaction geography (ZIP -> DMA) dimension, both CDPs (replaces USP_POPULATE_TRANSACTION_GEOGRAPHY_ADHOC ->
-- rpt."Transaction - Geography Adhoc"): US billing-address ZIPs (Digital) and physical store ZIPs (Physical).
-- Grain: one row per ZIP (id = hash of ZIP; physical store row wins when a ZIP appears in both).
-- Follows the deployed procedure exactly (legacy is the source of truth): distinct rows, one row per ZIP ordered only
-- by channel. NOTE: when a ZIP has several states in the address data, Snowflake keeps one of them arbitrarily -
-- the same behaviour as the procedure - so the State of those ZIPs can vary between runs (DMA, country, id do not).
with zip_dma as (

    select * from {{ ref('stg_ds_dev_joan__zip_dma_cell') }}

),

digital as (

    select distinct
        dma,
        zip,
        state,
        country,
        'Digital' as channel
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

),

physical as (

    {%- for b in ['jc', 'mw'] %}
    select distinct
        z.dma,
        z.zip,
        o.state,
        o.country,
        'Physical' as channel
    from zip_dma as z
    inner join {{ ref('stg_cdp_' ~ b ~ '__organizationsummary') }} as o
        on o.zip = z.zip
       and o.type = 'Physical'
    {% if not loop.last %}union{% endif %}
    {%- endfor %}

),

geographies as (

    select * from digital
    union
    select * from physical
    union
    -- Member for transactions without a ZIP.
    select null, null, null, null, null

)

select
    dma,
    zip,
    state,
    country,
    {{ legacy_hash_key(['zip'], trailing='') }} as id
from geographies
qualify row_number() over (partition by zip order by channel desc) = 1

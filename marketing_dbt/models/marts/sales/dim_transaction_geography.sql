-- Transaction geography (ZIP -> DMA) dimension, both CDPs (replaces USP_POPULATE_TRANSACTION_GEOGRAPHY_ADHOC ->
-- rpt."Transaction - Geography Adhoc"): US billing-address ZIPs (Digital) and physical store ZIPs (Physical).
-- Grain: one row per ZIP (id = hash of ZIP; physical store row wins when a ZIP appears in both).
-- Mirrors the deployed procedure statement by statement (legacy is the source of truth): five DISTINCT selects
-- (J.Crew addresses, Madewell addresses, J.Crew stores, Madewell stores, empty member) combined with UNION, then one
-- row per ZIP ordered by channel only. NOTE: a ZIP that appears with several states keeps one of them arbitrarily in
-- the procedure too (ROW_NUMBER over channel only), so the State of those ZIPs can differ between runs.
with zip_dma as (

    select * from {{ ref('stg_ds_dev_joan__zip_dma_cell') }}

),

cte as (

    {%- for b in ['jc', 'mw'] %}
    select distinct
        l2.dma,
        case when a2.country = 'US' then a2.zip else null end as zip,
        case when a2.country = 'US' then a2.state else null end as state,
        a2.country,
        'Digital' as channel
    from {{ ref('stg_cdp_' ~ b ~ '__address') }} as a2
    inner join zip_dma as l2
        on (case when a2.country = 'US' then a2.zip else null end) = l2.zip

    union
    {% endfor %}

    {%- for b in ['jc', 'mw'] %}
    select distinct
        l2.dma,
        l2.zip,
        os.state,
        os.country,
        'Physical' as channel
    from zip_dma as l2
    inner join {{ ref('stg_cdp_' ~ b ~ '__organizationsummary') }} as os
        on l2.zip = os.zip
       and os.type = 'Physical'

    union
    {% endfor %}

    -- Member for transactions without a ZIP.
    select null, null, null, null, null

)

select
    dma,
    zip,
    state,
    country,
    {{ legacy_hash_key(['zip'], trailing='') }} as id
from cte
qualify row_number() over (partition by zip order by channel desc) = 1

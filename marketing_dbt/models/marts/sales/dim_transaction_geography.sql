{#-
    Transaction geography (ZIP -> DMA) dimension, both CDPs (replaces USP_POPULATE_TRANSACTION_GEOGRAPHY_ADHOC ->
    rpt."Transaction - Geography Adhoc"): US billing-address ZIPs (Digital) and physical store ZIPs (Physical).
    Mirrors the deployed procedure statement by statement: five DISTINCT selects (J.Crew addresses, Madewell addresses,
    J.Crew stores, Madewell stores, empty member) combined with UNION, then one row per ZIP ordered by channel.
    The procedure has no rule for a ZIP that appears with several states in the same channel, so Snowflake keeps one
    of them arbitrarily. To stay identical to the signed-off legacy table, this model is incremental: it is seeded once
    from rpt."Transaction - Geography Adhoc" and, for such ZIPs, keeps the state already stored when that state is still
    one of the candidates (otherwise the legacy channel ordering decides). full_refresh=false protects the seeded picks.
    Grain: one row per ZIP (id = hash of ZIP; physical store row wins when a ZIP appears in both).
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='id',
        full_refresh=false
    )
}}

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
    c.dma,
    c.zip,
    c.state,
    c.country,
    {{ legacy_hash_key(['c.zip'], trailing='') }} as id
from cte as c
{% if is_incremental() %}
left join {{ this }} as prev
    on equal_null(prev.zip, c.zip)
{% endif %}
qualify row_number() over (
    partition by c.zip
    order by
        c.channel desc
        {% if is_incremental() %}, iff(equal_null(c.state, prev.state), 0, 1){% endif %}
) = 1

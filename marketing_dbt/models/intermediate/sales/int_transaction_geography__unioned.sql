{{ config(materialized='ephemeral') }}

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

select *
from cte

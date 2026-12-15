{{ config(materialized='ephemeral') }}

-- Payment method / payment combination dimension, both CDPs (second statement of
-- USP_POPULATE_TRANSACTION_ATTRIBUTES_ADHOC -> rpt."Transaction - Payment Method").
-- Grain: one row per paymentmethodid x payment combination (payments_hash_key joins to the facts).
with brand_payments as (

    {%- for b in ['jc', 'mw'] %}
    select distinct
        x.paymentmethodid,
        p.payment_methods,
        p.payments_hash_key,
        pm.description,
        pm.type
    from {{ ref('stg_cdp_' ~ b ~ '__transactionpaymentmethodxref') }} as x
    inner join {{ ref('int_transaction_payments_' ~ b ~ '__aggregated_to_transactions') }} as p
        on p.transactionid = x.transactionid
    left join {{ ref('stg_cdp_' ~ b ~ '__paymentmethod') }} as pm
        on pm.id = x.paymentmethodid
    where date(x.transactiontimestamp) >= '{{ var('payment_method_start_date') }}'::date
    {% if not loop.last %}union{% endif %}
    {%- endfor %}

    union

    -- Member for transactions without payment rows.
    select null, null, {{ legacy_hash_key(['null'], trailing='') }}, null, null

)

select
    paymentmethodid,
    payment_methods,
    payments_hash_key,
    description,
    type
from brand_payments
qualify row_number() over (partition by paymentmethodid, payment_methods, payments_hash_key order by description, type) = 1

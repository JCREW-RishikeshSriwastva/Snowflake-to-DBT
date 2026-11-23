-- Payment-method combination per transaction (payment_list / payment_info CTEs in Adhoc_Transaction_MW.sql and
-- Transaction - Attributes  Adhoc.sql). Grain: one row per transactionid.
select
    transactionid,
    listagg(distinct paymentmethodid, ',') within group (order by paymentmethodid) as payment_methods,
    {{ legacy_hash_key(['payment_methods'], trailing='') }} as payments_hash_key
from {{ ref('stg_cdp_mw__transactionpaymentmethodxref') }}
where date(transactiontimestamp) >= '{{ var('payment_method_start_date') }}'::date
group by transactionid

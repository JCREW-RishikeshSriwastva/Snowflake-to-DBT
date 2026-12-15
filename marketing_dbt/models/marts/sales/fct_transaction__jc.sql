{{
    config(
        materialized='table',
        cluster_by=['transaction_date']
    )
}}

select *
from {{ ref('int_transactions_jc__enriched') }}

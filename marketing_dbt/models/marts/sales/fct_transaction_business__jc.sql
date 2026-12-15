select *
from {{ ref('int_business_transactions_jc__enriched') }}

select *
from {{ ref('int_business_transactions_mw__enriched') }}

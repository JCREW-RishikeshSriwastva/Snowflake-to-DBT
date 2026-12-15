select *
from {{ ref('int_transaction_status_periods__keyed') }}

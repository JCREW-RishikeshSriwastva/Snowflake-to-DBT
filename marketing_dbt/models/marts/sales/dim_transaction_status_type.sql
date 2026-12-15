select *
from {{ ref('int_transaction_status_types__keyed') }}

select *
from {{ ref('int_transaction_loyalty_combinations__keyed') }}

select *
from {{ ref('int_transaction_payment_methods__combined') }}

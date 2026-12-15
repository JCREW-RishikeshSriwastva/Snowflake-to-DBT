select *
from {{ ref('int_passport_customers__identified') }}

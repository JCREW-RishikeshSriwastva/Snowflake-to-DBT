select *
from {{ ref('int_coupon_facts__combined') }}

select *
from {{ ref('int_loyalty_tier_snapshots__combined') }}

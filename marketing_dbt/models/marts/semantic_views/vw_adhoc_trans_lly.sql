select *
from {{ ref('int_adhoc_transactions__filtered_to_lly') }}

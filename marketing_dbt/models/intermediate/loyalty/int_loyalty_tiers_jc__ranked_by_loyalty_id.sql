-- Highest tier per loyalty id per fiscal week, from the weekly history. Equivalent of the
-- rpt.customer_jc_snapshot_tier lookup read by the PASSPORT COUPON procedure
-- (that table's producer is not in the procedure set; see README). Grain: loyalty_id x fiscalyear x fiscalweek.
select
    s.external_customer_id as loyalty_id,
    s.top_tier_name as loyalty_tier,
    s.fiscalyear,
    s.fiscalquarter,
    s.fiscalmonth,
    s.fiscalweek,
    c.fiscal_week_sequence_number as week_seq,
    s.date,
    s.tier_sort
from {{ ref('int_loyalty_snapshots_jc__filtered_to_week_end') }} as s
left join {{ ref('int_calendar__enriched') }} as c
    on c.date = s.date
-- Legacy match: the procedure orders by tier_sort DESC, which puts an empty tier first.
qualify row_number() over (partition by s.external_customer_id, s.fiscalyear, s.fiscalweek order by s.tier_sort desc nulls first, s.top_tier_name) = 1

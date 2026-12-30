{{ config(materialized='table', tags=['jc', 'mw']) }}

select *
from {{ ref('int_calendar__enriched') }}
where fiscal_day_of_week = 7
  and fiscal_year >= {{ var('loyalty_snapshot_start_fiscal_year') }}
  and date < current_date()

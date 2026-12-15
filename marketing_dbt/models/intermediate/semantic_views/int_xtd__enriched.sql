{{ config(materialized='ephemeral') }}

-- XTD period lookup plus the last-9-weeks date keys (replaces EDW_MARKETING_PRD.ANALYTICS.XTD). Legacy column names.
-- Legacy reads RPT.DATE, which only holds fiscal dates through yesterday, so the calendar is limited the same way here
-- (dates without a fiscal year / week would otherwise rank first in the DESC ordering).
with calendar as (

    select id, fiscal_year, fiscal_week, fiscal_day_of_week, date
    from {{ ref('dim_marketing_date') }}
    where to_date(date) < current_date()
      and fiscal_year is not null
      and fiscal_week is not null

),

dd as (

    select distinct id
    from calendar
    qualify dense_rank() over (order by fiscal_year desc, fiscal_week desc) <= 9

),

wtd_l9w_completed_days as (

    select distinct id
    from calendar
    where fiscal_day_of_week <= (
        select max(fiscal_day_of_week)
        from calendar
        where to_date(date) = current_date() - 2
    )
    qualify dense_rank() over (order by fiscal_year desc, fiscal_week desc) <= 9

)

select
    "XTD Date",
    "As Of Name",
    "As Of Date",
    "As Of Date Sort",
    "XTD Name Sort",
    "XTD Name",
    "XTD Name Date",
    "XTD",
    "XTD Name Date Sort",
    "Basic Flag",
    "XTD Date Key",
    "Date Key",
    "Optimized XTDs",
    "XTD2",
    "XTD2 Sort",
    "XTD Name2",
    null as "L9W Flag"
from {{ source('edwprd_rpt', 'xtd') }}

union all

select
    null, null, null, null, null, null, null, null, null, null, null,
    id,
    null, null, null, null,
    'L9W'
from dd

union all

select
    null, null, null, null, null, null, null, null, null, null, null,
    id,
    null, null, null, null,
    'L9W Running'
from wtd_l9w_completed_days

{{ config(materialized='ephemeral') }}

-- Adhoc transactions for the last two fiscal years (replaces EDW_MARKETING_PRD.ANALYTICS.VW_ADHOC_TRANS_L2Y).
-- Legacy: RPT."Adhoc_Transaction" joined to RPT.ADHOC_DATE on "Fiscal Year" >= 'FY2025'. Only the fiscal year of
-- ADHOC_DATE is used, so the marketing calendar supplies it. Legacy column names (Power BI).
select
    {{ legacy_adhoc_transaction_columns('t') }}
from {{ ref('fct_transaction__jc') }} as t
inner join {{ ref('dim_marketing_date') }} as d
    on t.transaction_date = d.id
   and d.fiscal_year >= 2025

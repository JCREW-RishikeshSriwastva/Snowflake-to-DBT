{{ config(materialized='ephemeral') }}

-- Adhoc transactions for FY2024 plus the customer-only rows (replaces EDW_MARKETING_PRD.ANALYTICS.VW_ADHOC_TRANS_LLY).
-- Legacy: FY2024 rows of RPT."Adhoc_Transaction" UNION the rows with a NULL "Transaction Date". Legacy column names.
select
    {{ legacy_adhoc_transaction_columns('t') }}
from {{ ref('fct_transaction__jc') }} as t
inner join {{ ref('dim_marketing_date') }} as d
    on t.transaction_date = d.id
   and d.fiscal_year = 2024

union

select
    {{ legacy_adhoc_transaction_columns('t') }}
from {{ ref('fct_transaction__jc') }} as t
where t.transaction_date is null

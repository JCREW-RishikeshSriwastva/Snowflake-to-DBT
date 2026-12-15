{{ config(materialized='ephemeral') }}

-- Coupon fact for both brands (replaces EDW_MARKETING_PRD.ANALYTICS.FACT_COUPON_TABLE). Legacy column names.
-- Legacy: PASSPORT COUPON STATS AND USAGE UNION MADEWELL COUPON STATS AND USAGE, each LEFT JOINed to the distinct
-- (Master Customer Key, Transaction ID) pairs of RPT."Transaction" / RPT."Transaction MW". Those two tables are no
-- longer refreshed by any procedure, so they are read as-is.
with pw_transaction as (

    select distinct "Master Customer Key", "Transaction ID"
    from {{ source('edw_marketing_rpt_frozen', 'transaction') }}

),

mw_transaction as (

    select distinct "Master Customer Key", "Transaction ID"
    from {{ source('edw_marketing_rpt_frozen', 'transaction_mw') }}

)

select
    ts."Master Customer Key",
    cp.issue_date_id as "Issue Date Id",
    cp.brand as "Brand",
    cp.redemption_brand as "Redemption Brand",
    cp.loyalty_tier as "Loyalty Tier",
    cp.brand_sort as "Brand Sort",
    cp.code as "Code",
    cp.reward_name as "Reward Name",
    cp.status as "Status",
    cp.loyalty_coupon_id as "Loyalty Coupon Id",
    cp.expiration_date_id as "Expiration Date Id",
    cp.used_date_id as "Used Date Id",
    cp.transaction_date_id as "Transaction Date Id",
    cp.employee_flag as "Employee Flag",
    cp.organization_id as "Organization ID",
    cp.days_to_usage as "Days to Usage",
    cp.distribution_channel as "Distribution Channel",
    cp.status_type as "Status Type",
    cp.dmd_revenue as "DMD Revenue",
    cp.dmd_units as "DMD Units",
    cp.dmd_cost_basis as "DMD Cost Basis",
    cp.rewards_amount as "Rewards Amount",
    cp.transaction_id as "Transactions",
    cp.jccc_tender as "JCCC Tender",
    cp.jccc_cardholder as "JCCC Cardholder",
    cp.jccc_customers_cardholders_filter as "JCCC Customers / Cardholders filter",
    null as "Employee Status at Transaction",
    null as fp
from {{ ref('fct_coupon_usage__jc') }} as cp
left join pw_transaction as ts
    on cp.transaction_id = ts."Transaction ID"

union

select
    ts."Master Customer Key",
    cp.issue_date_id,
    cp.brand,
    cp.redemption_brand,
    cp.loyalty_tier,
    cp.brand_sort,
    cp.code,
    cp.reward_name,
    cp.status,
    cp.loyalty_coupon_id,
    cp.expiration_date_id,
    cp.used_date_id,
    cp.transaction_date_id,
    cp.employee_flag,
    cp.organization_id,
    cp.days_to_usage,
    cp.distribution_channel,
    cp.status_type,
    cp.dmd_revenue,
    cp.dmd_units,
    cp.dmd_cost_basis,
    cp.rewards_amount,
    cp.transaction_id,
    null,
    null,
    null,
    null,
    null
from {{ ref('fct_coupon_usage__mw') }} as cp
left join mw_transaction as ts
    on cp.transaction_id = ts."Transaction ID"

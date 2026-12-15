{{ config(materialized='ephemeral') }}

-- Madewell customer key dimension (replaces USP_POPULATE_MADEWELL_CUSTOMER -> RPT."MADEWELL CUSTOMER").
-- Every CDP master customer plus the FY2023 master customers of the 2024-03-08 transaction archive; "Customer Id" is
-- RANK() over MASTERCUSTOMERID descending, recomputed on every build as in the procedure.
-- Grain: one row per mastercustomerid.
with all_customers as (

    select distinct mastercustomerid
    from {{ ref('stg_cdp_mw__customersummary') }}

    union

    select distinct t.mastercustomerid
    from {{ source('ds_dev_archive', 'transactionsummary_mw_20240308') }} as t
    left join {{ ref('int_calendar__enriched') }} as ts
        on ts.date = to_date(t.transactiontimestamp)
    where ts.fiscal_year = 2023

)

select
    mastercustomerid,
    rank() over (order by mastercustomerid desc) as customer_id,
    current_timestamp() as last_modified_date
from all_customers

{{ config(materialized='ephemeral') }}

-- J.Crew / Factory customer key dimension with credit card flags
-- (replaces USP_POPULATE_PASSPORT_CUSTOMER -> RPT."PASSPORT CUSTOMER").
-- "Customer Id" is DENSE_RANK() over MASTERCUSTOMERID descending, recomputed on every build as in the procedure; open
-- cards (no close date, or 9999-01-01 / 1900-01-01) get today's date as close date.
-- Grain: one row per distinct customer-summary attribute combination (legacy SELECT DISTINCT).
with all_customers as (

    select distinct
        mastercustomerid,
        case when c_plccflag = 'Y' then 1 else 0 end as c_plccflag,
        to_number(to_char(c_plccsignupdate, 'YYYYMMDD')) as c_plccsignupdate,
        to_number(to_char(c_plccclosedate, 'YYYYMMDD')) as c_plccclosedate,
        case when c_cobrandflag = 'Y' then 1 else 0 end as c_cobrandflag,
        to_number(to_char(c_cobrandsignupdate, 'YYYYMMDD')) as c_cobrandsignupdate,
        to_number(to_char(c_cobrandclosedate, 'YYYYMMDD')) as c_cobrandclosedate
    from {{ ref('stg_cdp_jc__customersummary') }}

)

select
    mastercustomerid,
    dense_rank() over (order by mastercustomerid desc) as customer_id,
    c_plccflag,
    c_plccsignupdate,
    case
        when c_plccflag = 1 and (c_plccclosedate is null or c_plccclosedate in (99990101, 19000101))
            then to_char(current_date(), 'YYYYMMDD')::integer
        else c_plccclosedate::integer
    end as c_plccclosedate,
    c_cobrandflag,
    c_cobrandsignupdate,
    case
        when c_cobrandflag = 1 and (c_cobrandclosedate is null or c_cobrandclosedate in (99990101, 19000101))
            then to_char(current_date(), 'YYYYMMDD')::integer
        else c_cobrandclosedate::integer
    end as c_cobrandclosedate
from all_customers

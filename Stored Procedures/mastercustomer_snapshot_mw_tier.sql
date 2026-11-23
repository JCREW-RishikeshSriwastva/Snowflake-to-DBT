CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_MADEWELL_CUSTOMER_TIER()
RETURNS VARCHAR(100)
LANGUAGE SQL
EXECUTE AS OWNER
AS '
begin

-- Identify affected mastercustomer and customer records for incremental processing

create or replace temporary table temp.cdp_affected_masters as
with cte as
(
    select distinct customerid, mastercustomerid
    from temp.cdp_customer cc
    join temp.cdp_mastercustomer mc on cc.id = mc.customerid
),
cte2 as
(
    select distinct customerid, mastercustomerid
    from cdp.public.customer cc
    join cdp.public.mastercustomer mc on cc.id = mc.customerid
),
changed as
(

    select c1.customerid, c1.mastercustomerid, c2.mastercustomerid as c2_mastercustomerid
    from cte2 c1
    full outer join cte c2 on c1.customerid = c2.customerid
    where c1.mastercustomerid <> c2.mastercustomerid or c2.mastercustomerid is null or c1.mastercustomerid is null
)

select mastercustomerid from changed where mastercustomerid is not null
union
select c2_mastercustomerid from changed where c2_mastercustomerid is not null;

-- Identify affected customer records for incremental processing

create or replace temporary table temp.cdp_affected_customers as

select distinct mc.customerid, cc.c_loyaltyid, mc.mastercustomerid
from cdp.public.customer cc
join cdp.public.mastercustomer mc on cc.id = mc.customerid
join temp.cdp_affected_masters am on am.mastercustomerid = mc.mastercustomerid
where mc.customerid is not null

union

select distinct mc.customerid, cc.c_loyaltyid, mc.mastercustomerid
from 
temp.cdp_customer cc
join temp.cdp_mastercustomer mc on cc.id = mc.customerid
join temp.cdp_affected_masters am on am.mastercustomerid = mc.mastercustomerid
where mc.customerid is not null;

-- Delete affected mastercustomer

delete from rpt.mastercustomer_snapshot_tier
where exists
(
    select 1
    from temp.cdp_affected_customers am
    where am.mastercustomerid = mastercustomer_snapshot_tier.mastercustomerid
);

-- Process only effected mastercustomer

insert into rpt.mastercustomer_snapshot_tier
with mastercustomer as
(
    select
    mastercustomerid,
    customerid,
    from
    cdp.public.mastercustomer
    where 1 = 1
    and customerid is not null
), 
customer as
(
    select
    c_loyaltyid,
    id
    from
    cdp.public.customer
    where 1 = 1
    and c_loyaltyid is not null
)
select *
from
(
    select
        l.*,
        mc.mastercustomerid
    from
    (
        select
        c.id,
        l.*
        from
        (
            select * 
            from
                (select distinct
                    c.external_customer_id as loyalty_id,  
                    c.top_tier_name as loyalty_tier,  
                    c.fiscalyear, 
                    c.fiscalmonth,
                    c.fiscalquarter,
                    c.fiscalweek,
                    date,
                    case when c.top_tier_name = ''Insider'' then 1 when c.top_tier_name = ''Star'' then 2 when c.top_tier_name = ''Icon'' then 3 when c.top_tier_name = ''Icon+'' then 4 end as tier_sort
                from rpt.prd_mw_customers_snapshot as c
                join temp.cdp_affected_customers cc on cc.c_loyaltyid = c.external_customer_id
                )
            qualify row_number() over (partition by loyalty_id, fiscalyear, fiscalweek order by tier_sort desc) = 1
        ) as l
        join customer as c on c.c_loyaltyid = l.loyalty_id
    ) l
    left join mastercustomer as mc on mc.customerid = l.id
    qualify rank() over (partition by mastercustomerid, fiscalyear, fiscalweek order by tier_sort desc) = 1
)
qualify rank() over (partition by mastercustomerid, fiscalyear, fiscalweek order by loyalty_id desc) = 1;

-- Create or replace temporary tables for incremental processing

create or replace table temp.cdp_customer
as
select * from cdp.public.customer;

create or replace table temp.cdp_mastercustomer 
as
select * from cdp.public.mastercustomer;

-- Add full load for weekly snapshot rows to this rpt.prd_mw_customers_snapshot table

insert into rpt.prd_mw_customers_snapshot
(
    top_tier_name,
    external_customer_id,
    fiscalyear,
    fiscalmonth,
    fiscalweek,
    fiscalquarter,
    date,
    tier_sort
)
select
top_tier_name,
external_customer_id,
fiscalyear,
fiscalmonth,
fiscalweek,
fiscalquarter,
dateinunix::date as date,
case when top_tier_name = ''Insider'' then 1 when top_tier_name = ''Star'' then 2 when top_tier_name = ''Icon'' then 3 when top_tier_name = ''Icon+'' then 4 end as tier_sort
from
loyalty.mw_prd.prd_mw_customers_snapshot
join cdp.public.timesummary t ON date(snapshot_date) = date(t.dateinunix) + 1 and fiscaldayofweek = 7 and fiscalyear >= 2024 and snapshot_date = current_date::date
where 1 = 1
and external_customer_id is not null;

-- Full load for mastercustomer_snapshot_tier table for weekly data

insert into rpt.mastercustomer_snapshot_tier
with mastercustomer as
(
    select
    mastercustomerid,
    customerid,
    from
    cdp.public.mastercustomer
    where 1 = 1
    and customerid is not null
), 
customer as
(
    select
    c_loyaltyid,
    id
    from
    cdp.public.customer
    where 1 = 1
    and c_loyaltyid is not null
)
select *
from
(
    select
        l.*,
        mc.mastercustomerid
    from
    (
        select
        c.id,
        l.*
        from
        (
            select * 
            from
                (
                    select distinct
                    c.external_customer_id as loyalty_id,  
                    c.top_tier_name as loyalty_tier,  
                    c.fiscalyear, 
                    c.fiscalmonth,
                    c.fiscalquarter,
                    c.fiscalweek,
                    date,
                    case when c.top_tier_name = ''Insider'' then 1 when c.top_tier_name = ''Star'' then 2 when c.top_tier_name = ''Icon'' then 3 when c.top_tier_name = ''Icon+'' then 4 end as tier_sort
                    from rpt.prd_mw_customers_snapshot as c
                    where date = (current_date::date - 1)
                )
            qualify row_number() over (partition by loyalty_id, fiscalyear, fiscalweek order by tier_sort desc) = 1
        ) as l
        join customer as c on c.c_loyaltyid = l.loyalty_id
    ) l
    left join mastercustomer as mc on mc.customerid = l.id
    qualify rank() over (partition by mastercustomerid, fiscalyear, fiscalweek order by tier_sort desc) = 1
)
qualify rank() over (partition by mastercustomerid, fiscalyear, fiscalweek order by loyalty_id desc) = 1;

end;
';
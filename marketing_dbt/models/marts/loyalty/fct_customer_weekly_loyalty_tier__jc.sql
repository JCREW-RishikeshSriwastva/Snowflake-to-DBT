{#-
    Master-customer loyalty tier at each fiscal week end (replaces rpt.mastercustomer_jc_snapshot_tier (USP_POPULATE_PASSPORT_CUSTOMER_TIER)).
    Incremental, like the procedure (legacy is the source of truth): past weeks are never rebuilt, so rows of
    customers later removed from CDP stay, exactly as in the legacy table. Each run:
      1. pre-hook: deletes every week of the master customers whose customer -> master mapping changed since the
         previous run (compared with the mapping copy <model>__prev_mapping, as the procedure does with its TEMP copies),
      2. inserts the full history of those masters (and of brand-new masters) from the weekly snapshot history,
      3. inserts the new week(s) for every customer (procedure: "full load for weekly data").
    full_refresh=false protects the history. First run: seed this table from the legacy table and
    <model>__prev_mapping from the legacy TEMP copies (see README).
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false,
        on_schema_change='append_new_columns',
        pre_hook="""
            {% if is_incremental() %}
            -- Procedure: temp.cdp_affected_masters - masters whose customer -> master link changed since the last run
            -- (current CDP vs the copy saved by the previous run), including customers added or removed.
            delete from {{ this }}
            where mastercustomerid in (
                with prev as (
                    select customerid, mastercustomerid from {{ this.database }}.{{ this.schema }}.{{ this.identifier }}__prev_mapping
                ),
                cur as (
                    select distinct mc.customerid, mc.mastercustomerid
                    from {{ ref('stg_cdp_jc__customer') }} as c
                    inner join {{ ref('stg_cdp_jc__mastercustomer') }} as mc on mc.customerid = c.id
                ),
                changed as (
                    select cur.mastercustomerid as m1, prev.mastercustomerid as m2
                    from cur
                    full outer join prev on prev.customerid = cur.customerid
                    where cur.mastercustomerid <> prev.mastercustomerid
                       or cur.mastercustomerid is null
                       or prev.mastercustomerid is null
                )
                select m1 from changed where m1 is not null
                union
                select m2 from changed where m2 is not null
            )
            {% endif %}
        """,
        post_hook="""
            -- Procedure: create or replace temp.cdp_customer / temp.cdp_mastercustomer (mapping copy for the next run).
            create or replace table {{ this.database }}.{{ this.schema }}.{{ this.identifier }}__prev_mapping as
            select distinct mc.customerid, mc.mastercustomerid
            from {{ ref('stg_cdp_jc__customer') }} as c
            inner join {{ ref('stg_cdp_jc__mastercustomer') }} as mc on mc.customerid = c.id
        """
    )
}}

-- Grain: one row per mastercustomerid x fiscalyear x fiscalweek (NULL mastercustomerid: one row per week).
with weekly as (

    select * from {{ ref('int_loyalty_tiers_jc__ranked_by_loyalty_id') }} as l
    {% if is_incremental() %}
    -- Only the rows this run needs (filtered before the ranking below, so a run does not scan the whole history):
    -- the new week(s) for everyone, plus the full history of masters that have no rows left in this table.
    where l.date > (select coalesce(max(date), '1900-01-01'::date) from {{ this }})
       or l.loyalty_id in (
            select c.c_loyaltyid
            from {{ ref('stg_cdp_jc__customer') }} as c
            inner join {{ ref('stg_cdp_jc__mastercustomer') }} as mc on mc.customerid = c.id
            where c.c_loyaltyid is not null
              and not exists (select 1 from {{ this }} as x where x.mastercustomerid = mc.mastercustomerid)
       )
    {% endif %}

),

customer as (

    select id, c_loyaltyid from {{ ref('stg_cdp_jc__customer') }} where c_loyaltyid is not null

),

mastercustomer as (

    select mastercustomerid, customerid from {{ ref('stg_cdp_jc__mastercustomer') }} where customerid is not null

),

tiers as (

    select
        c.id,
        l.loyalty_id,
        l.loyalty_tier,
        l.fiscalyear,
        l.fiscalmonth,
        l.fiscalquarter,
        l.fiscalweek,
        l.date,
        l.week_seq,
        l.tier_sort,
        mc.mastercustomerid
    from weekly as l
    inner join customer as c
        on c.c_loyaltyid = l.loyalty_id
    -- Legacy match: loyalty ids without a CDP master customer are kept with a NULL mastercustomerid (LEFT JOIN, as
    -- the procedure does). The procedure's two RANK() tie-breaks never produced ties in the legacy table, so
    -- ROW_NUMBER with the same ordering gives the same rows and guarantees one row per master / week.
    left join mastercustomer as mc
        on mc.customerid = c.id
    qualify row_number() over (
        partition by mc.mastercustomerid, l.fiscalyear, l.fiscalweek
        order by l.tier_sort desc nulls last, l.loyalty_id desc, c.id desc
    ) = 1

)

select t.*
from tiers as t
{% if is_incremental() %}
where
    -- new week(s) for everyone
    t.date > (select coalesce(max(date), '1900-01-01'::date) from {{ this }})
    -- full history of masters with no rows left (mapping changed -> deleted by the pre-hook, or new master)
    or (
        t.mastercustomerid is not null
        and not exists (select 1 from {{ this }} as x where x.mastercustomerid = t.mastercustomerid)
    )
{% endif %}

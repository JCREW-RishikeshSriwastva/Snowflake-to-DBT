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

{{ publish_customer_weekly_loyalty_tiers(ref('int_customer_weekly_loyalty_tiers_jc__joined'), this, is_incremental(), 'jc') }}

{#-
    Stable integer key per (mastercustomerid, source) across both CDPs (replaces USP_POPULATE_MASTERCUSTOMER_IDS
    -> rpt.mastercustomer_ids). Keys are assigned once and never renumbered: append-only incremental with
    full_refresh=false. Seed the first run from the legacy table (CLONE) to keep the keys BI already uses.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false
    )
}}

{{ publish_master_customer_key(ref('int_master_customer_keys__unioned'), this, is_incremental()) }}

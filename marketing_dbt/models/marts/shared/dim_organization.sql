{#-
    Store / organization dimension for both CDPs (replaces USP_POPULATE_ORGANIZATION_ADHOC -> RPT."Organization ADHOC").
    Same logic as the procedure: the table is rebuilt from the CDP organization summaries on every run, but
    organizationid is read back from the previous table by store id ("Id"), and stores seen for the first time get
    MAX(organizationid) + ROW_NUMBER() ordered by store id. Stores that no longer exist in the source are dropped (post_hook).
    Incremental with full_refresh=false because the procedure reads its own previous output: seed the first run once
    from the legacy table.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='store_id',
        full_refresh=false,
        on_schema_change='append_new_columns',
        post_hook="delete from {{ this }} where store_id not in (select id from {{ ref('stg_cdp_jc__organizationsummary') }} union select id from {{ ref('stg_cdp_mw__organizationsummary') }})"
    )
}}

{{ publish_organization(ref('int_organizations__enriched'), this, is_incremental()) }}

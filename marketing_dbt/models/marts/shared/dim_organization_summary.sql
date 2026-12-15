{#-
    Organization summary dimension (replaces USP_POPULATE_ORGANIZATION_SUMMARY -> RPT."ORGANIZATION SUMMARY").
    Same logic as the procedure: rebuilt from the CDP organization summaries on every run; "Id" is read back from the
    previous table by ORGANIZATIONID (store id), and rows seen for the first time get MAX("Id") + ROW_NUMBER() ordered
    by ORGANIZATIONID. Rows that no longer exist in the source are dropped (post_hook). Incremental with
    full_refresh=false because the procedure reads its own previous output: seed the first run once from the legacy table.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key=['organizationid', 'brand_name'],
        full_refresh=false,
        on_schema_change='append_new_columns',
        post_hook="delete from {{ this }} where organizationid not in (select id from {{ ref('stg_cdp_jc__organizationsummary') }} union select id from {{ ref('stg_cdp_mw__organizationsummary') }})"
    )
}}

{{ publish_organization_summary(ref('int_organization_summaries__combined'), this, is_incremental()) }}

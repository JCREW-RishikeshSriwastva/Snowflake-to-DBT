{#-
    Marketing channel dimension (replaces USP_POPULATE_GA_CHANNEL -> RPT."GA CHANNEL"). Append-only: new attribute
    combinations get MAX(id) + RANK, existing ids never change (full_refresh=false). Seed the first run from the legacy
    table (CLONE); FY2023 archive tables are not read (their combinations are in the cloned history).
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false
    )
}}

{{ publish_ga_channel(ref('int_ga_channels__classified'), this, is_incremental()) }}

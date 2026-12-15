{#-
    Promo message dimension (replaces USP_POPULATE_PROMO_DIMENSION -> RPT."DIM PROMO"). Same logic as the procedure:
    message ids of Identified Demand / Shipped transactions from the first day of fiscal year (current FY - 2) of both
    CDPs plus the FY2023 archive tables; only (messageid, promo group) pairs not already in the table are added, with
    id = MAX(existing id) + RANK() OVER (ORDER BY messageid). Existing ids never change, so the model reads its own
    previous output: incremental append with full_refresh=false; seed the first run once from the legacy table.
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false
    )
}}

{{ publish_promo(ref('int_promo_messages__grouped'), this, is_incremental()) }}

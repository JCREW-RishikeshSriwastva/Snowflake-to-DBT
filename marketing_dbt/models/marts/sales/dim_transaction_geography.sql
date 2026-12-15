{#-
    Transaction geography (ZIP -> DMA) dimension, both CDPs (replaces USP_POPULATE_TRANSACTION_GEOGRAPHY_ADHOC ->
    rpt."Transaction - Geography Adhoc"): US billing-address ZIPs (Digital) and physical store ZIPs (Physical).
    Mirrors the deployed procedure statement by statement: five DISTINCT selects (J.Crew addresses, Madewell addresses,
    J.Crew stores, Madewell stores, empty member) combined with UNION, then one row per ZIP ordered by channel.
    The procedure has no rule for a ZIP that appears with several states in the same channel, so Snowflake keeps one
    of them arbitrarily. To stay identical to the signed-off legacy table, this model is incremental: it is seeded once
    from rpt."Transaction - Geography Adhoc" and, for such ZIPs, keeps the state already stored when that state is still
    one of the candidates (otherwise the legacy channel ordering decides). full_refresh=false protects the seeded picks.
    Grain: one row per ZIP (id = hash of ZIP; physical store row wins when a ZIP appears in both).
-#}
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='id',
        full_refresh=false
    )
}}

{{ publish_transaction_geography(ref('int_transaction_geography__unioned'), this, is_incremental()) }}

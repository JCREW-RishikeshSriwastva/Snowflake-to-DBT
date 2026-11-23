{{
    config(
        materialized='table',
        unique_key='contact_id',
        tags=['cdp_customer','cdp']
    )
}}

{#-
  SFMC MW contacts at intermediate grain: built on stg_cdp__mw_customer_sfmc_contacts_extract
  (raw mw_contacts_extract shaped + deduped there). Adds contact_id / mw_source_customer_id aliases for joins.
  rowcreated is computed as MIN(ingested_datetime) per contact_id from the raw source so that the
  earliest-seen timestamp is preserved alongside the latest record. bm_cust_nbr is not provided by
  this feed, so it is emitted as NULL to keep the schema aligned with the unified customer source.
-#}

WITH min_ingested AS (
    SELECT
        contact_id,
        MIN(ingested_datetime) AS rowcreated
    FROM {{ source('src_cdp_raw','mw_contacts_extract') }}
    GROUP BY contact_id
)

SELECT
    s.customer_id AS contact_id,
    s.source_customer_id AS mw_source_customer_id,
    s.* EXCLUDE (customer_id, source_customer_id),
    CAST(NULL AS VARCHAR) AS bm_cust_nbr,
    mi.rowcreated
FROM {{ ref('stg_cdp__mw_customer_sfmc_contacts_extract') }} AS s
LEFT JOIN min_ingested AS mi
    ON mi.contact_id = s.customer_id

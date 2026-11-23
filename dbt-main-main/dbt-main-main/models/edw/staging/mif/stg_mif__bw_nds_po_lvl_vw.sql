/*
Purpose: Stage drop ship purchase-order line activity from MIF.
Source: mif.mif_mif_reporting.bw_nds_po_lvl_vw
Grain: One row per order_line_pk + order_status.
*/

WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('mif', 'bw_nds_po_lvl_vw')) }}
    FROM {{ source('mif', 'bw_nds_po_lvl_vw') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['bm_ln', 'status']) }} AS pk,
        bm_ln AS order_line_pk,
        status AS order_status,
        sku AS material_id,
        order_type,
        -- Known order_type values: 'US-ND-MW' (99.99% of grain keys) and 'NORDSTROM' (23 grain keys, legacy artifact).
        -- 'US-ND-JC' and 'US-ND-FA' do not appear in the raw source — only Madewell Nordstrom orders exist currently.
        -- 'NORDSTROM' rows get NULL for distribution_channel and store_number; negligible impact on reporting.
        DECODE(order_type, 'US-ND-JC', 'W3', 'US-ND-FA', 'W4', 'US-ND-MW', 'W6', NULL) AS distribution_channel,
        DECODE(order_type, 'US-ND-JC', 'W5WJ', 'US-ND-FA', 'W5WF', 'US-ND-MW', 'W5WM', NULL) AS store_number,
        COALESCE(
            TRY_TO_TIMESTAMP_NTZ(TRIM(TO_VARCHAR(nd_ord_create_dttm)), 'YYYYMMDD HH24:MI:SS'),
            TRY_TO_TIMESTAMP_NTZ(TRIM(TO_VARCHAR(nd_ord_create_dttm)), 'YYYYMMDD')
        ) AS dropship_order_created_at,
        bm_po AS order_id,
        nd_po AS dropship_purchase_order_number,
        amount,
        units,
        _fivetran_synced AS last_synced_at
    FROM source
    -- unclean source data: source rows have duplicates on order_line_pk + order_status
    -- (source bm_ln + status). Keep the latest Fivetran-synced row per key so staging grain stays unique.
    -- Some duplicate keys also differ on nd_ord_create_dttm (mostly null vs value or two timestamps in case of real data discrepency);
    -- amount/units do not conflict. Latest sync is used for the date as well.
    -- Source nd_ord_create_dttm lands as varchar (e.g. '20241126 22:11:49'); parsed to dropship_order_created_at.
    -- Observation: nd_ord_create_date from source is actually ship date (zolshdt) from legacy demand table.
    -- Hence different date against an orderline with same status is data issues. (106 cases out of 231K as of 8/25/2026)
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY bm_ln, status
        ORDER BY _fivetran_synced DESC
    ) = 1
)

SELECT
    pk,
    order_line_pk,
    order_status,
    material_id,
    order_type,
    distribution_channel,
    store_number,
    dropship_order_created_at,
    DATE(dropship_order_created_at) AS dropship_order_date,
    order_id,
    dropship_purchase_order_number,
    amount,
    units,
    last_synced_at
FROM renamed

WITH

source AS (

    SELECT
        {{ dbt_utils.star(from = source('sap','ekko_v')) }}
    FROM {{ source('sap', 'ekko_v') }}

),

renamed AS (

    SELECT
        mandt AS client_id,
        ebeln AS purchase_document_id,
        bukrs AS company_code,
        bsart AS document_type,
        {{general_indicator_flag('loekz', 'L')}} AS delete_flag,
        statu AS document_status, --additional
        aedat AS doc_updated_at,
        lifnr AS vendor_id,
        zterm AS payment_terms_id,
        ekorg AS purchasing_org,
        ekgrp AS purchasing_group,
        waers AS currency,
        bedat AS document_date,
        angnr AS procurement_type, -- procurement_type name shows biz intent better than just initial_reorder
        ihran AS in_store_date,
        kunnr AS customer_id, --additional
        inco1 AS incoterms,
        knumv AS document_condition_number,
        kalsm AS pricing_method_code, 
        exnum AS foreign_trade_number,
        frgke AS document_release_indicator,
        saiso AS season_code,
        saisj AS season_year,
        zasn_number AS asn_number, --using abbreviation since asn is universally recognized acronym in PO world
        {{ is_deleted_flag() }},
        glchangetime AS last_synced_at,

    FROM source

)

SELECT * FROM renamed

WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 'jcrew_paxar_log')) }}
    FROM {{ source('sap', 'jcrew_paxar_log') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'ebeln', 'counter', 'werks', 'style']) }} AS pk,
        mandt AS client_id,
        ebeln AS purchase_document_id,
        TRY_TO_NUMBER(counter) AS document_revision,
        glrequest AS glue_request,
        bsart AS document_type,
        lifnr AS vendor_id,
        style AS generic_id,
        werks AS store_number,
        ROUND(comp_price, 2) AS push_price,
        ROUND(sales_price, 2) AS sell_price,
        TRY_TO_TIMESTAMP_NTZ(send_date_time, 'YYYYMMDDHH24MISS') AS push_timestamp,
        changed_by AS changed_by,
        price_retail AS retail_price_ticket_code,
        glchangetime AS last_synced_at,
        merge_timestamp AS merged_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed

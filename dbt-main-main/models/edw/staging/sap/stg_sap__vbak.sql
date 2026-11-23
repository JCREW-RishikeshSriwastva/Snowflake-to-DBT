WITH

source AS (

    SELECT 
      {{ dbt_utils.star(from = source('sap','vbak_v')) }}
     FROM {{ source('sap', 'vbak_v') }}

),

renamed AS (

        SELECT
                bstdk AS order_date,
                erdat AS created_at,
                mandt AS client_id,
                vbeln AS sales_document_id,
                vtweg AS distribution_channel,
                vkorg AS sales_organization,
                auart AS sales_document_type,
                waerk AS document_currency,
                vdatu AS promised_date,
                glchangetime AS last_synced_at,
                {{ is_deleted_flag() }}
        FROM source

)

SELECT * FROM renamed

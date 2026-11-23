/*
    Need to investigate with Tim if this table is still needed
    No longer connected into new store, columns not available. Tim is using to filter out "bad" store records in one of his models
*/
WITH

source AS (

    SELECT * FROM {{ source('sap', 't001l_v') }}

),

renamed AS (

    SELECT
        werks AS store_number,
        lgort AS storage_location,
        lgobe AS storage_location_description,
        glchangetime AS last_synced_at,


    FROM source

)

SELECT * FROM renamed

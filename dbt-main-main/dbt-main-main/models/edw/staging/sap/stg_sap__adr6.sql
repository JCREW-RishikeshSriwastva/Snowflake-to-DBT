WITH

source AS (

    SELECT * FROM {{ source('sap', 'adr6_v') }}

),

renamed AS (

    SELECT
        addrnumber AS address_number,
        smtp_addr AS email_address,
        glchangetime AS last_synced_at

    FROM source

)

SELECT * FROM renamed

WITH

source AS (

    SELECT * FROM {{ source('sap', 'knb1_v') }}

),

renamed AS (

    SELECT
        kunnr AS customer_id,
        zindt AS last_interest_calc_date,
        glchangetime AS last_synced_at

    FROM source
    WHERE last_interest_calc_date is not null

)

SELECT * FROM renamed

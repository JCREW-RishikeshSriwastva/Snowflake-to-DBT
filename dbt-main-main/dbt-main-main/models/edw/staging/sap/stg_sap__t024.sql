WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't024_v')) }}
    FROM {{ source('sap', 't024_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'ekgrp']) }} AS pk,
        mandt AS client_id,
        ekgrp AS purchasing_group,
        eknam AS purchasing_group_description,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed

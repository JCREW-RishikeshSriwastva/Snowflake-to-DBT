WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't16fb_v')) }}
    FROM {{ source('sap', 't16fb_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'frgke']) }} AS pk,
        mandt AS client_id,
        frgke AS release_indicator,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed

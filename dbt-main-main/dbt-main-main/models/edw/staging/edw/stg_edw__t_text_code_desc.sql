WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('edw', 't_text_code_desc')) }}
    FROM {{ source('edw', 't_text_code_desc') }}

),

renamed AS (

    SELECT
        tablename,
        text_code,
        text_description,
        update_ts AS updated_at
    FROM source

)

SELECT * FROM renamed

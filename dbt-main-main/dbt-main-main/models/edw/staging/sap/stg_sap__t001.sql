WITH source AS (
    SELECT * FROM {{ source('sap', 't001_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'bukrs']) }} AS pk,
        mandt AS client_id,
        bukrs AS company_code,
        butxt AS company_code_description,
        land1 AS country,
        waers AS currency,
        spras AS language_key,
        ktopl AS chart_of_accounts,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns

WITH season_texts AS (

    SELECT
        client_id,
        season_code,
        season_description
    FROM {{ ref('stg_sap__t6wst') }}
    WHERE language_key = 'E'

),

seasons AS (

    SELECT
        client_id,
        season_code
    FROM {{ ref('stg_sap__t6wsp') }}
    WHERE is_deleted = FALSE

)

SELECT
    season_texts.season_code,
    season_texts.season_description,
    CURRENT_TIMESTAMP() AS updated_at
FROM season_texts
INNER JOIN seasons
    ON season_texts.client_id = seasons.client_id
        AND season_texts.season_code = seasons.season_code

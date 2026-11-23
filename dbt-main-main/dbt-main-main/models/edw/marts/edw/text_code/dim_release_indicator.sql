WITH release_indicator_texts AS (

    SELECT
        client_id,
        release_indicator,
        release_indicator_description
    FROM {{ ref('stg_sap__t16fe') }}
    WHERE language_key = 'E'
        AND is_deleted = FALSE

),

release_indicators AS (

    SELECT
        client_id,
        release_indicator
    FROM {{ ref('stg_sap__t16fb') }}
    WHERE is_deleted = FALSE

)

SELECT
    release_indicator_texts.release_indicator,
    release_indicator_texts.release_indicator_description,
    CURRENT_TIMESTAMP() AS updated_at
FROM release_indicator_texts
INNER JOIN release_indicators
    ON release_indicator_texts.client_id = release_indicators.client_id
        AND release_indicator_texts.release_indicator = release_indicators.release_indicator

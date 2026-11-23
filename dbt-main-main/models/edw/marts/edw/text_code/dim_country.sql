WITH country_texts AS (

    SELECT
        client_id,
        country_code,
        country_description
    FROM {{ ref('stg_sap__t005t') }}
    WHERE language_key = 'E'
        AND is_deleted = FALSE

),

countries AS (

    SELECT
        client_id,
        country_code
    FROM {{ ref('stg_sap__t005') }}
    WHERE is_deleted = FALSE

)

SELECT
    country_texts.country_code,
    country_texts.country_description,
    NOT (
        UPPER(TRIM(country_texts.country_description)) IN ('DO NOT USE', 'ALL COUNTRIES')
        OR country_texts.country_code = 'ALL'
    ) AS is_selector_eligible,
    CURRENT_TIMESTAMP() AS updated_at
FROM country_texts
INNER JOIN countries
    ON country_texts.client_id = countries.client_id
        AND country_texts.country_code = countries.country_code

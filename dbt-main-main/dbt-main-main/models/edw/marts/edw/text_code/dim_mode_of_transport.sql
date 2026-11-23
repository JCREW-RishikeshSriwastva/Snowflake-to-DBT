-- SAP native key is LAND1 + EXPVZ. This dim keeps one row per EXPVZ.
-- Prefer country ALL when that text exists. Otherwise keep the first country code.

WITH mode_of_transport_texts AS (

    SELECT
        client_id,
        country_code,
        item_shipping_method,
        mode_of_transport_description
    FROM {{ ref('stg_sap__t618t') }}
    WHERE language_key = 'E'
        AND is_deleted = FALSE

),

modes_of_transport AS (

    SELECT
        client_id,
        country_code,
        item_shipping_method
    FROM {{ ref('stg_sap__t618') }}
    WHERE is_deleted = FALSE

),

checked_texts AS (

    SELECT
        texts.client_id,
        texts.country_code,
        texts.item_shipping_method,
        texts.mode_of_transport_description
    FROM mode_of_transport_texts AS texts
    INNER JOIN modes_of_transport AS modes
        ON texts.client_id = modes.client_id
            AND texts.country_code = modes.country_code
            AND texts.item_shipping_method = modes.item_shipping_method

),

preferred_country AS (

    SELECT
        client_id,
        item_shipping_method,
        COALESCE(
            MAX(IFF(country_code = 'ALL', country_code, NULL)),
            MIN(country_code)
        ) AS country_code
    FROM checked_texts
    GROUP BY client_id, item_shipping_method

)

SELECT
    checked_texts.item_shipping_method,
    checked_texts.mode_of_transport_description,
    CURRENT_TIMESTAMP() AS updated_at
FROM checked_texts
INNER JOIN preferred_country
    ON checked_texts.client_id = preferred_country.client_id
        AND checked_texts.item_shipping_method = preferred_country.item_shipping_method
        AND checked_texts.country_code = preferred_country.country_code

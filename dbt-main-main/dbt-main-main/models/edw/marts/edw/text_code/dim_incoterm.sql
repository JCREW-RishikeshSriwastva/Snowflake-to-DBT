WITH incoterm_texts AS (

    SELECT
        client_id,
        incoterms,
        incoterm_description
    FROM {{ ref('stg_sap__tinct') }}
    WHERE language_key = 'E'
        AND is_deleted = FALSE

),

incoterms AS (

    SELECT
        client_id,
        incoterms
    FROM {{ ref('stg_sap__tinc') }}
    WHERE is_deleted = FALSE

)

SELECT
    incoterm_texts.incoterms,
    incoterm_texts.incoterm_description,
    CURRENT_TIMESTAMP() AS updated_at
FROM incoterm_texts
INNER JOIN incoterms
    ON incoterm_texts.client_id = incoterms.client_id
        AND incoterm_texts.incoterms = incoterms.incoterms

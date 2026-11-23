-- SAP native key is BSTYP + BSART. This dim keeps one row per BSART.
-- Prefer purchasing document category F when that text exists (FO, NB, UB).
-- Types with no F row keep their only remaining category.

WITH document_type_texts AS (

    SELECT
        client_id,
        purchasing_document_category,
        document_type,
        document_type_desc
    FROM {{ ref('stg_sap__t161t') }}
    WHERE language_key = 'E'
        AND is_deleted = FALSE

),

document_types AS (

    SELECT
        client_id,
        purchasing_document_category,
        document_type
    FROM {{ ref('stg_sap__t161') }}
    WHERE is_deleted = FALSE

),

purchase_order_types AS (

    SELECT DISTINCT document_type
    FROM document_type_texts
    WHERE purchasing_document_category = 'F'

)

SELECT
    document_type_texts.document_type AS purchasing_document_type_code,
    document_type_texts.document_type_desc AS purchasing_document_type_description,
    CURRENT_TIMESTAMP() AS updated_at
FROM document_type_texts
INNER JOIN document_types
    ON document_type_texts.client_id = document_types.client_id
        AND document_type_texts.purchasing_document_category = document_types.purchasing_document_category
        AND document_type_texts.document_type = document_types.document_type
LEFT JOIN purchase_order_types
    ON document_type_texts.document_type = purchase_order_types.document_type
WHERE document_type_texts.purchasing_document_category = 'F'
    OR purchase_order_types.document_type IS NULL

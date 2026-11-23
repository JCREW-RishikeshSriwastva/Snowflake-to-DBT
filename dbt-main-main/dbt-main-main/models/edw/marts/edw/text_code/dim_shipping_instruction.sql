WITH shipping_instruction_texts AS (

    SELECT
        client_id,
        shipping_instructions,
        shipping_instruction_description
    FROM {{ ref('stg_sap__t027b') }}
    WHERE language_key = 'E'
        AND is_deleted = FALSE

),

shipping_instructions AS (

    SELECT
        client_id,
        shipping_instructions
    FROM {{ ref('stg_sap__t027a') }}
    WHERE is_deleted = FALSE

)

SELECT
    shipping_instruction_texts.shipping_instructions,
    shipping_instruction_texts.shipping_instruction_description,
    CURRENT_TIMESTAMP() AS updated_at
FROM shipping_instruction_texts
INNER JOIN shipping_instructions
    ON shipping_instruction_texts.client_id = shipping_instructions.client_id
        AND shipping_instruction_texts.shipping_instructions = shipping_instructions.shipping_instructions

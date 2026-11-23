WITH conditions AS (
    SELECT 
        document_condition_number,
        condition_item_number,
        condition_type,
        rate
    FROM {{ ref('stg_sap__konv') }}
    WHERE application_id = 'M'  
    -- Purchasing conditions only
    AND condition_type IN ('ZMIS', 'ZDUT', 'ZCOM', 'ZBRO', 'ZFRA')
)

SELECT
    document_condition_number,
    condition_item_number,
    
    -- Percentage rates
    MAX(CASE WHEN condition_type = 'ZMIS' THEN rate ELSE 0 END) as misc_charge_percent,
    MAX(CASE WHEN condition_type = 'ZDUT' THEN rate ELSE 0 END) as duty_percent,
    MAX(CASE WHEN condition_type = 'ZCOM' THEN rate ELSE 0 END) as commission_percent,
    MAX(CASE WHEN condition_type = 'ZBRO' THEN rate ELSE 0 END) as broker_fee_percent,
    MAX(CASE WHEN condition_type = 'ZFRA' THEN rate ELSE 0 END) as freight_rate

FROM conditions
GROUP BY ALL

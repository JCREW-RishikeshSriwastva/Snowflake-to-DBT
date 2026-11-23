{{
    config(
        materialized='view',
        tags=['transunion','cdp']
    )
}}

SELECT 
    * EXCLUDE(lastprocessed),
    lastprocessed AS last_processed_datetime
FROM 
    {{ source('src_cdp_ire','mw_ire_resolved') }}
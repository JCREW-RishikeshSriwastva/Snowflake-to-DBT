WITH source AS (
    SELECT *
    FROM {{ source('edw', 't_zrt_c01pl') }}
    WHERE calday > 20161231 
            AND curtype=20
           -- Here we restricted only the store with numeric value. 
           -- Because in the history 't_zrt_c01pl' table, we have alphanumeric value which is not available in t_store parent table. 

), 

renamed AS (
    SELECT
        calday AS store_plan_date,
        plant AS store_number,
        'IP' AS ip_ss,
        zstr_plan AS amount,
        curtype AS currency_type,     
    FROM source

), 

final as (
    SELECT 
        -- format of this pk needs to match the format from the sharepoint files
        {{ dbt_utils.generate_surrogate_key(['store_plan_date','store_number','ip_ss']) }} AS pk, -- the function here uses the store_plan_date from CTE renamed, not the changed format below
        TO_DATE(TO_CHAR(store_plan_date),'YYYYMMDD') AS store_plan_date,
        store_number,
        ip_ss,
        amount,
        currency_type,
        CURRENT_TIMESTAMP() AS updated_at
    FROM renamed

)

SELECT * FROM final
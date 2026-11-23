WITH source AS (
    SELECT *
    FROM {{ source('edw', 't_store_budget') }}

), 

renamed AS (
    SELECT
        calday AS store_budget_date,
        plant AS store_number,
        zflag AS ip_ss,
        zstr_pln AS amount,
        curtype AS currency_type,     
    FROM source

), 

final as (
    SELECT 
        -- format of this pk needs to match the format from the sharepoint files
        {{ dbt_utils.generate_surrogate_key(['store_budget_date','store_number','ip_ss']) }} AS pk, -- the function here uses the store_budget_date from CTE renamed, not the changed format below
        TO_DATE(TO_CHAR(store_budget_date),'YYYYMMDD') AS store_budget_date,
        store_number,
        ip_ss,
        amount,
        currency_type,
        CURRENT_TIMESTAMP() AS updated_at
    FROM renamed

)

SELECT * FROM final
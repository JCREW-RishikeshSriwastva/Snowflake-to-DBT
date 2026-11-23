{{
    config(
        materialized = 'incremental',
        unique_key= 'pk',
        incremental_strategy= 'merge',
        merge_exclude_columns = ['created_at'],
        on_schema_change= 'sync_all_columns',
        sort = 'store_plan_date',
    )
}}
 
WITH fa AS (

    SELECT 
        pk,
        store_plan_date, 
        store_number,
        ip_ss,  
        amount
     FROM {{ ref('stg_sharepoint__store_plan_fa') }}
     
), 

jc AS (
 
    SELECT 
        pk,
        store_plan_date, 
        store_number,
        ip_ss,  
        amount
     FROM {{ ref('stg_sharepoint__store_plan_jc') }}
         
), 

mw AS (
 
    SELECT 
        pk,
        store_plan_date, 
        store_number,
        ip_ss,  
        amount
    FROM {{ ref('stg_sharepoint__store_plan_mw') }}
       
), t001w as 
(
     SELECT

        store_number

    FROM {{ ref('stg_sap__t001w') }}
)
,

legacy_filtered AS (
    -- move transformations and filters from staging to here
    SELECT 
        pk,
        store_plan_date,
        store_number,
        ip_ss,
        SUM(amount) AS amount
    FROM {{ ref('stg_edw__t_zrt_c01pl') }}
    WHERE store_plan_date > '2016-12-31'
        AND currency_type = 20
    GROUP BY pk, store_plan_date, store_number, ip_ss
), 

combined AS (
    SELECT pk,store_plan_date,store_number,ip_ss,amount FROM mw
        UNION
    SELECT pk,store_plan_date,store_number,ip_ss,amount FROM fa
        UNION
    SELECT pk,store_plan_date,store_number,ip_ss,amount FROM jc

)

{% if not is_incremental() %}
/* only on the first run:
    Filter legacy to:
  only grab records where there's a legacy pk, no matching sharepoint file pk
*/
    , non_overlapped_historical AS (
        SELECT 
            legacy.*
        FROM combined new 
        FULL OUTER JOIN legacy_filtered legacy
            ON new.pk = legacy.pk
        WHERE 
            legacy.pk IS NOT NULL
            AND new.pk IS NULL 

    )
{% endif %}

, final_combined AS (

    SELECT 
        pk, 
        store_plan_date, 
        store_number, 
        ip_ss, 
        amount 
    FROM combined
    {% if not is_incremental() %}
        UNION
        SELECT 
            pk,
            store_plan_date,
            store_number,
            ip_ss,
            amount 
        FROM non_overlapped_historical
    {% endif %}
   
)

SELECT 
    pk,
    store_plan_date,
    f.store_number,
    ip_ss,
    amount,
    current_timestamp() as created_at,
    current_timestamp() as updated_at
FROM final_combined f
inner join t001w t
on f.store_number=t.store_number

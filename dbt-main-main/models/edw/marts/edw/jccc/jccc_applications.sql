{{ config(
    materialized='incremental',
    unique_key='record_hash'
) }}

{% if is_incremental() %}
WITH latest_dates AS (
    SELECT 
        MAX(record_created_date) AS max_created_date, 
        COALESCE(MAX(record_updated_date), MAX(record_created_date), '1990-01-01') AS max_updated_date
    FROM {{ this }}
)
{% endif %}

SELECT 
    calendar_day,
    trans_store,
    home_store,
    associate_number,
    number_of_applications,
    record_created_date,
    record_updated_date,
    provider,
    {{dbt_utils.generate_surrogate_key([
        'record_created_date',
        'record_updated_date',
        'trans_store',
        'associate_number',
        'provider'])}} AS record_hash
FROM {{ ref('int_jccc_applications_unionize') }}

{% if is_incremental() %}
WHERE 
    record_created_date > (SELECT max_created_date FROM latest_dates)
    OR 
    record_updated_date > (SELECT max_updated_date FROM latest_dates)
{% endif %}
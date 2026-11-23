WITH source AS (
    SELECT * FROM {{ source('edw', 't_rpa_c01') }}
)

SELECT
    comp_code AS company_code,
    curtype AS currency_type,
    distr_chan AS distribution_channel,
    fiscper AS fiscal_period,
    fiscyear AS fiscal_year,
    plant AS store_number,
    rt_salhour AS sale_hour,
    retailcost AS retail_cost,
    update_ts,
    TRY_TO_DATE(calday, 'YYYYMMDD') AS calendar_day
FROM source

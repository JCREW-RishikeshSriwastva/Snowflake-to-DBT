WITH

source AS (

    SELECT * FROM {{ source('sap', 'wrf1_v') }}

),

renamed AS (

    SELECT
        locnr AS customer_id,
        eroed AS store_opened_date,
        schld AS store_closed_date,
        layvr AS layout,
        verfl AS store_total_size,
        posws AS store_currency,
        glchangetime AS last_synced_at,
        YEAR(eroed) AS store_opened_year,
        CASE WHEN (store_closed_date IS NOT NULL AND store_closed_date <= CURRENT_DATE()) THEN 'X'
            WHEN store_opened_date > CURRENT_DATE() THEN 'O'
            WHEN store_opened_date + 364 < CURRENT_DATE() THEN 'C'
            ELSE 'N'
        END AS store_comp_indicator,
        CASE WHEN (moab1 = '23:59:59' AND mobi2 = '23:59:59') THEN NULL
            ELSE CONCAT(moab1, '-', mobi2)
        END AS store_hours_mon,
        CASE WHEN (diab1 = '23:59:59' AND dibi2 = '23:59:59') THEN NULL
            ELSE CONCAT(diab1, '-', dibi2)
        END AS store_hours_tus,
        CASE WHEN (miab1 = '23:59:59' AND mibi2 = '23:59:59') THEN NULL
            ELSE CONCAT(miab1, '-', mibi2)
        END AS store_hours_wed,
        CASE WHEN (doab1 = '23:59:59' AND dobi2 = '23:59:59') THEN NULL
            ELSE CONCAT(doab1, '-', dobi2)
        END AS store_hours_thu,
        CASE WHEN (frab1 = '23:59:59' AND frbi2 = '23:59:59') THEN NULL
            ELSE CONCAT(frab1, '-', frbi2)
        END AS store_hours_fri,
        CASE WHEN (saab1 = '23:59:59' AND sabi2 = '23:59:59') THEN NULL
            ELSE CONCAT(saab1, '-', sabi2)
        END AS store_hours_sat,
        CASE WHEN (soab1 = '23:59:59' AND sobi2 = '23:59:59') THEN NULL
            ELSE CONCAT(soab1, '-', sobi2)
        END AS store_hours_sun

    FROM source

)

SELECT * FROM renamed

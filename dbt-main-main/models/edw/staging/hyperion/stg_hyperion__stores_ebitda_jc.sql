{{
    config(
        materialized = 'view'
    )
}}

WITH source AS (
    SELECT
        CAST(date_day AS DATE) AS date_day,
        LTRIM(SPLIT_PART(store_number, '_', 2), '0') AS store_number,
        damages_rtl AS damages,
        shrink,
        alterations,
        freight,
        other,
        other_cogs,
        payroll,
        utilities,
        maintenance,
        advertising,
        total_supplies,
        telephone,
        visual,
        travel_entertainment,
        postage,
        security,
        armored_car_service,
        exempt_payroll,
        fringe_payroll,
        store_name,
        es_payroll as enterprise_selling_payroll,
    FROM {{ source('src_hyperion', 'stores_ebitda_jc') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['date_day', 'store_number']) }} AS pk,
    date_day,
    store_number,
    store_name,
    CAST(damages AS NUMBER(38,10)) as damages,
    CAST(shrink AS NUMBER(38,10)) as shrink,
    CAST(alterations AS NUMBER(38,10)) as alterations,
    CAST(freight AS NUMBER(38,10)) as freight,
    CAST(other AS NUMBER(38,10)) as other,
    CAST(other_cogs AS NUMBER(38,10)) as other_cogs,
    CAST(payroll AS NUMBER(38,10)) as payroll,
    CAST(utilities AS NUMBER(38,10)) as utilities,
    CAST(maintenance AS NUMBER(38,10)) as maintenance,
    CAST(advertising AS NUMBER(38,10)) as advertising,
    CAST(total_supplies AS NUMBER(38,10)) as total_supplies,
    CAST(telephone AS NUMBER(38,10)) as telephone,
    CAST(visual AS NUMBER(38,10)) as visual,
    CAST(travel_entertainment AS NUMBER(38,10)) as travel_entertainment,
    CAST(postage AS NUMBER(38,10)) as postage,
    CAST(security AS NUMBER(38,10)) as security,
    CAST(armored_car_service AS NUMBER(38,10)) as armored_car_service,
    CAST(exempt_payroll AS NUMBER(38,10)) as exempt_payroll,
    CAST(fringe_payroll AS NUMBER(38,10)) as fringe_payroll,
    CAST(enterprise_selling_payroll AS NUMBER(38,10)) as enterprise_selling_payroll,
    CURRENT_TIMESTAMP AS updated_at
FROM source

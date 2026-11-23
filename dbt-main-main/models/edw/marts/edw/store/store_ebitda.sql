WITH unioned AS (
    {{ dbt_utils.union_relations(
        relations=[
            ref('stg_hyperion__stores_ebitda_fa'), 
            ref('stg_hyperion__stores_ebitda_jc'),
            ref('stg_hyperion__stores_ebitda_mw')
        ],
        source_column_name="brand"
    ) }}
)

SELECT
    pk,
    date_day,
    store_number,
    UPPER(RIGHT(brand, 2)) as brand,
    damages,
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
    enterprise_selling_payroll,
    updated_at
FROM unioned

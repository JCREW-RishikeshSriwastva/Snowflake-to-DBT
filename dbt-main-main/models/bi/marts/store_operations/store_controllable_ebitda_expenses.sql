{{
    config(
        materialized='view'
    )
}}

select 
date_day as date, 
store_number, 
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
enterprise_selling_payroll
from {{ ref('store_ebitda') }}

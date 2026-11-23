{{ config(severity='warn') }}
/*
    Objective: To detect style-level material_id with no currently active ZOPR price record in SAP A905.
    Styles are identified by is_sku = FALSE in dim_initial_pricing.
    Output rows serve as a data quality alert to raise with the SAP team.
    One known active case as of 2026-05-15: P3411 / S200 (SAP date gap confirmed).
*/
SELECT
    material_id,
    sales_organization,
    MAX(valid_to) AS latest_valid_to
FROM {{ ref('dim_initial_pricing') }}
WHERE is_sku = FALSE
GROUP BY
    material_id,
    sales_organization
HAVING NOT BOOLOR_AGG(is_latest_current_price)

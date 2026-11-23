/*
    Control Report: Initial Pricing

    Purpose: Compare initial pricing records (ZOPR) from legacy T_PRICING with new dim_initial_pricing.

    Legacy side filters applied:
      - condition_type = 'ZOPR'              : initial pricing records only
      - valid_from != valid_to               : spot prices excluded, matching int model filter
      - distribution_channel is blank        : ZOPR records always have blank distribution channel in legacy
      - INNER JOIN to stg_sap__a905          : drops ghost rows fabricated by BW to fill SAP date gaps;
                                               also drops SAP-deleted records (is_deleted = FALSE filter)
                                               that legacy might still carry.

    To get detailed rows that are not aligned, take the Snowflake query generated from this model
    and replace: select * from final
          with: select * from all_records where in_a = false or in_b = false order by 1
*/

{% set old_initial_pricing %}

SELECT
    TRIM(legacy.material_id)                                                        AS material_id,
    TRIM(legacy.sales_organization)                                                 AS sales_organization,
    legacy.valid_from,
    legacy.valid_to,
    -- rt_confmat is blank for style-level records in BW; fall back to material_id
    -- to match our model's COALESCE(mara.style_material_id, material_id) behavior
    COALESCE(
        NULLIF(LTRIM(legacy.style_material_id, '0'), ''),
        LTRIM(legacy.material_id, '0')
    )                                                                               AS style_material_id,
    TRIM(legacy.currency)                                                           AS currency,
    CAST(legacy.amount AS NUMBER(38, 2))                                            AS amount
FROM {{ ref('stg_edw__t_pricing') }} AS legacy
/*
  since our model is a subset of humongously diverse t_pricing
  so have to do below filtering to bring both on same parity
*/
INNER JOIN {{ ref('stg_sap__a905') }} AS a905 -- to cut out ghost rows noise
    ON  LTRIM(a905.material_id,'0')        = LTRIM(legacy.material_id,'0')
    AND TRIM(a905.sales_organization) = TRIM(legacy.sales_organization)
    AND a905.valid_from               = legacy.valid_from
    AND a905.condition_type           = 'ZOPR'
    AND a905.is_deleted               = FALSE
WHERE legacy.condition_type         = 'ZOPR' -- to only consider initial pricing records
    AND legacy.valid_from          != legacy.valid_to -- to exclude spot prices
    AND legacy.distribution_channel = '' -- to exclude distribution channel rows

{% endset %}


{% set new_initial_pricing %}

SELECT
    material_id,
    sales_organization,
    valid_from,
    valid_to,
    LTRIM(style_material_id, '0')           AS style_material_id,
    currency,
    COALESCE(amount, 0)                     AS amount
FROM {{ ref('dim_initial_pricing') }}

{% endset %}


{{
    audit_helper.compare_queries(
        a_query     = old_initial_pricing,
        b_query     = new_initial_pricing,
        primary_key = ['material_id', 'sales_organization', 'valid_from'],
        summarize   = true
    )
}}

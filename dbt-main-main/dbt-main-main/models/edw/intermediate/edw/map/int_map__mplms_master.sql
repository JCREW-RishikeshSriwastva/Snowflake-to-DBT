WITH mextn AS (
    SELECT
        assigned_to_style_id,
        assigned_style_color_id,
        color_id,
        period_id,
        plm_product_number,
        plm_color_way_number
    FROM {{ ref('stg_map__merworkingsetbaseextnmasterdata') }}
),

period AS (
    SELECT
        period_id,
        period_name,
        omni_working_sheet_quarter_id
    FROM {{ ref('stg_map__mapperiod') }}
),

plm AS (
    SELECT
        m.assigned_to_style_id,
        m.assigned_style_color_id,
        m.color_id,
        p.period_name,
        m.plm_product_number,
        m.plm_color_way_number,
        p.omni_working_sheet_quarter_id,
        MAX(p.omni_working_sheet_quarter_id) OVER (PARTITION BY m.assigned_to_style_id, m.color_id) AS max_omni_working_sheet_quarter_id
    FROM mextn AS m 
    LEFT JOIN period AS p 
        ON (m.period_id = p.period_id)
    WHERE
        m.plm_product_number IS NOT null 
        AND m.assigned_to_style_id IS NOT null 
        AND m.color_id IS NOT null
)
    SELECT DISTINCT
        assigned_to_style_id,
        assigned_style_color_id,
        color_id,
        plm_product_number,
        plm_color_way_number
    FROM plm
    WHERE plm.omni_working_sheet_quarter_id = plm.max_omni_working_sheet_quarter_id
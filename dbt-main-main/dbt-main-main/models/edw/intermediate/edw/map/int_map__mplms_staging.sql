WITH mextn AS (
    SELECT
        assigned_to_style_id,
        assigned_style_color_id,
        color_id,
        period_id,
        plm_staging_id,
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

merplmstaging as (
    SELECT
        plm_staging_id,
        product_description,
        colorway_description
    FROM {{ ref('stg_map__merplmstaging') }}
),

plm AS (
    SELECT
        m.assigned_to_style_id,
        m.assigned_style_color_id,
        m.color_id,
        p.period_name,
        m.plm_product_number,
        m.plm_color_way_number,
        sg.product_description,
        sg.colorway_description,
        p.omni_working_sheet_quarter_id,
        MAX(p.omni_working_sheet_quarter_id) OVER (PARTITION BY m.assigned_to_style_id, m.color_id) AS max_omni_working_sheet_quarter_id
    FROM mextn AS m 
    LEFT JOIN period AS p 
        ON (m.period_id = p.period_id)
    LEFT JOIN merplmstaging AS sg ON (m.plm_staging_id = sg.plm_staging_id)
    WHERE
        m.assigned_to_style_id IS NOT null 
        AND m.color_id IS NOT null
		AND sg.product_description IS NOT null
		AND sg.colorway_description IS NOT null   
)
    SELECT DISTINCT
        assigned_to_style_id,
        assigned_style_color_id,
        color_id,
        plm_product_number,
        plm_color_way_number,
        product_description,
        colorway_description
    FROM plm
    WHERE plm.omni_working_sheet_quarter_id = plm.max_omni_working_sheet_quarter_id
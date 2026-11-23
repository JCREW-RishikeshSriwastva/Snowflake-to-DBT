WITH mwbemd AS (
    SELECT 
        bind_base_working_set_id,
        period_id,
        copied_from_working_set_id,
        department_id,
        working_set_id
    FROM {{ ref('stg_map__plaworkingsetbaseextninputdata') }}
),
mbe AS (
    SELECT
        period_id,
        working_set_id,
        assigned_to_style_id,
        color_id,
        costing_channel_id,

    FROM {{ ref('stg_map__merworkingsetbaseextnmasterdata') }}
),
mextn AS (
    SELECT 
        period_id,
        assigned_to_style_id,
        color_id,
        dropped
    FROM {{ ref('stg_map__merworkingsetbaseextnmasterdata') }}
),
period AS (
    SELECT
        period_id,
        omni_working_sheet_quarter_id
    FROM {{ ref('stg_map__mapperiod') }}
),
max_per AS (
    SELECT
        assigned_to_style_id,
        color_id,
        MAX(p.omni_working_sheet_quarter_id) AS max_omni_working_sheet_quarter_id
    FROM mextn AS m, period AS p
    WHERE m.period_id = p.period_id 
        AND p.omni_working_sheet_quarter_id IS NOT null 
        AND m.dropped = 0 
    GROUP BY assigned_to_style_id, color_id
),

max_per_mapperiod AS (
    SELECT
        max_per.assigned_to_style_id,
        max_per.color_id,
        pd.period_id AS max_period
    FROM max_per, period AS pd
    WHERE max_per.max_omni_working_sheet_quarter_id = pd.omni_working_sheet_quarter_id
)
SELECT 
    mwbemd.bind_base_working_set_id,
    mwbemd.period_id,
    mwbemd.copied_from_working_set_id,
    mwbemd.department_id as department_id,
    mwbemd.working_set_id,
    mbe.assigned_to_style_id,
    mbe.color_id,
    mbe.costing_channel_id,
    s.style_code,
    s.department_id as style_department_id,
    s.style_description,
    s.price_position,
    s.base_style_code,
    s.style_id,
    s.base_style_id,
    s.body_length_id,
    s.customer_id,
    s.detail_id,
    s.dignity_id,
    s.fabric_main_id,
    s.fabric_specific_id,
    s.franchise_id,
    s.hem_id,
    s.label_id,
    s.merchfit_id,
    s.neck_line_rise_id,
    s.occasion_id,
    s.pattern_id,
    s.silhouette_id,
    s.sleeve_fit_box_id,
    s.stretch_id,
    s.sustainability_id,
    s.waist_id,
    s.charitable_id,
    s.extended_size_type_id,
    s.construction_id,
    s.gift_box_option_code,
    s.hem_option_code,
    s.knit_woven_option_code,
    s.retail_ticket_type,
    s.factory_ticket_type,
    s.technical_desc_line_1,
    s.technical_desc_line_2,
    s.technical_desc_line_3,
    s.technical_desc_line_4,
    s.technical_desc_line_5,
    s.web_occasion_id,
    s.web_silhouette_3_id,
    s.new_repeat_id,
    dep.department_name,
    dep.department_code,
    base.style_code as bs_style_code,
    base.base_style_code as bs_base_style_code,
    base.style_description as bs_style_description
FROM mwbemd
INNER JOIN mbe
    ON mwbemd.period_id = mbe.period_id
         AND mwbemd.copied_from_working_set_id = mbe.working_set_id
INNER JOIN {{ ref('stg_map__mapstyle') }} AS s
    ON mbe.assigned_to_style_id = s.style_id
INNER JOIN {{ ref('stg_map__mapbranddivisiondepartment') }} AS  dep
    ON mwbemd.department_id = dep.department_id
INNER JOIN {{ ref('stg_map__mapbrand') }} AS mb 
    ON dep.brand_id = mb.brand_id 
        AND mb.brand_name IN ('JCrew', 'Factory', 'Madewell')
LEFT JOIN {{ ref('stg_map__mapstyle') }} AS base ON s.base_style_id = base.style_id
WHERE mwbemd.working_set_id IN (
        SELECT working_set_id FROM mbe AS mwbemd, max_per_mapperiod AS a
        WHERE mbe.assigned_to_style_id = a.assigned_to_style_id 
            AND mbe.color_id = a.color_id 
            AND mwbemd.period_id = a.max_period
    )
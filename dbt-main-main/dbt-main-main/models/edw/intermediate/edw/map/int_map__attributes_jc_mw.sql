{{ 
    config(
        materialized='view',
        enabled=true
    )
}}

WITH mplms AS (
    SELECT
        assigned_to_style_id,
        assigned_style_color_id,
        color_id,
        plm_product_number,
        plm_color_way_number
    FROM {{ ref('int_map__mplms_master') }}
),

mplms2 AS (
    SELECT
        assigned_to_style_id,
        assigned_style_color_id,
        color_id,
        plm_product_number,
        plm_color_way_number,
        product_description,
        colorway_description
    FROM {{ ref('int_map__mplms_staging') }}
),

map_base AS (
    SELECT
        bind_base_working_set_id,
        period_id,
        copied_from_working_set_id,
        department_id,
        style_department_id,
        working_set_id,
        assigned_to_style_id,
        color_id,
        costing_channel_id,
        style_code,
        style_description,
        price_position,
        base_style_code,
        style_id,
        base_style_id,
        body_length_id,
        customer_id,
        detail_id,
        dignity_id,
        fabric_main_id,
        fabric_specific_id,
        COALESCE(franchise_id, 'NA') as franchise_id,
        hem_id,
        label_id,
        merchfit_id,
        neck_line_rise_id,
        occasion_id,
        pattern_id,
        silhouette_id,
        sleeve_fit_box_id,
        stretch_id,
        sustainability_id,
        waist_id,
        charitable_id,
        extended_size_type_id,
        construction_id,
        gift_box_option_code,
        hem_option_code,
        knit_woven_option_code,
        retail_ticket_type,
        factory_ticket_type,
        technical_desc_line_1,
        technical_desc_line_2,
        technical_desc_line_3,
        technical_desc_line_4,
        technical_desc_line_5,
        web_occasion_id,
        web_silhouette_3_id,
        new_repeat_id,
        department_name,
        department_code,
        bs_style_code,
        bs_base_style_code,
        bs_style_description
    FROM {{ ref('int_map__join_base_attributes') }}
)

SELECT
    mb.department_name,
    mb.department_code,
    cla.class_name,
    cla.class_code,
    scla.subclass_name,
    scla.subclass_code,
    mplms.plm_product_number,
    mplms2.product_description AS plm_product_description,
    mb.style_code AS style_key,
    mb.style_description,
    mplms.plm_color_way_number,
    mplms2.colorway_description AS plm_colorway_description,
    c.color_key,
    c.color_name,
    cf.color_family,
    ch.color_hue,
    cc.costing_channel AS channel,
    bl.body_length,
    bg.boy_girl,
    co.construction,
    cc.costing_channel,
    cu.customer,
    dwhm.denim_wash_heel_mw_group,
    dt.detail,
    dg.dignity,
    fm.fabric_main,
    fs.fabric_specific,
    fr.franchise,
    h.hem,
    lb.label,
    lo.longevity,
    mf.merchfit,
    nr.neck_line_rise,
    oc.occasion,
    pt.pattern,
    pp.price_point,
    dro.rollout_code AS direct_rollout_code,
    rro.rollout_code AS retail_rollout_code,
    mb.price_position,
    sil.silhouette_description,
    sfb.sleeve_fit_box,
    st.stretch,
    sus.sustainability,
    w.waist,
    sd.store_directive,
    bi.big_idea,
    ca1.custom_attribute AS custom_attribute1,
    ca2.custom_attribute AS custom_attribute2,
    ca3.custom_attribute AS custom_attribute3,
    ca4.custom_attribute AS custom_attribute4,
    cha.charitable AS charitable,
    CASE WHEN mb.bs_style_code IS null AND ext.extended_size_type IS null THEN COALESCE(mb.base_style_code, mb.style_code) ELSE COALESCE(mb.bs_base_style_code, mb.bs_style_code)
    END AS base_style,
    CASE WHEN mb.bs_style_code IS null AND ext.extended_size_type IS null THEN mb.style_description ELSE mb.bs_style_description END AS base_style_desc,
    COALESCE(ext.extended_size_type, 'Base') AS extended_size_type,
    mb.gift_box_option_code,
    mb.hem_option_code,
    mb.knit_woven_option_code,
    mb.retail_ticket_type,
    mb.factory_ticket_type,
    mb.technical_desc_line_1,
    mb.technical_desc_line_2,
    mb.technical_desc_line_3,
    mb.technical_desc_line_4,
    mb.technical_desc_line_5

FROM
    map_base AS mb
LEFT JOIN mplms
    ON mb.assigned_to_style_id = mplms.assigned_to_style_id
        AND mb.color_id = mplms.color_id

LEFT JOIN mplms2
    ON mb.assigned_to_style_id = mplms2.assigned_to_style_id
        AND mb.color_id = mplms2.color_id

LEFT JOIN {{ ref('stg_map__merworkingsetbaseproductattributes') }} AS mwbpa ON mb.bind_base_working_set_id = mwbpa.working_set_id AND mb.period_id = mwbpa.period_id

LEFT JOIN {{ ref('stg_map__merworkingsetbasemasterdata') }} AS mwbmd ON mb.period_id = mwbmd.period_id AND mb.bind_base_working_set_id = mwbmd.working_set_id

LEFT JOIN {{ ref('stg_map__mapbranddivisiondepartmentclass') }} AS cla ON mwbmd.class_id = cla.class_id

LEFT JOIN {{ ref('stg_map__mapbranddivisiondepartmentclasssubclass') }} AS scla ON mwbmd.subclass_id = scla.subclass_id


LEFT JOIN {{ ref('stg_map__cmapcustomattribute') }} AS ca1 ON mb.department_id = ca1.department_id AND mb.period_id = ca1.period_id AND mwbpa.custom_attribute1_id = ca1.custom_attribute_id AND ca1.custom_attribute_no = 1

LEFT JOIN {{ ref('stg_map__cmapcustomattribute') }} AS ca2 ON mb.department_id = ca2.department_id AND mb.period_id = ca2.period_id AND mwbpa.custom_attribute2_id = ca2.custom_attribute_id AND ca2.custom_attribute_no = 2

LEFT JOIN {{ ref('stg_map__cmapcustomattribute') }} AS ca3 ON mb.department_id = ca3.department_id AND mb.period_id = ca3.period_id AND mwbpa.custom_attribute3_id = ca3.custom_attribute_id AND ca3.custom_attribute_no = 3

LEFT JOIN {{ ref('stg_map__cmapcustomattribute') }} AS ca4 ON mb.department_id = ca4.department_id AND mb.period_id = ca4.period_id AND mwbpa.custom_attribute4_id = ca4.custom_attribute_id AND ca4.custom_attribute_no = 4

LEFT JOIN {{ ref('stg_map__cmapbodylength') }} AS bl ON mb.body_length_id = bl.body_length_id AND mb.style_department_id = bl.department_id

LEFT JOIN {{ ref('stg_map__cmapcolor') }} AS c ON mb.color_id = c.color_id

LEFT JOIN {{ ref('stg_map__mapstylecolor') }} AS msc ON mb.style_id = msc.style_id AND c.color_id = msc.color_id

LEFT JOIN {{ ref('stg_map__cmapboygirl') }} AS bg ON msc.boy_girl_id = bg.boy_girl_id

LEFT JOIN {{ ref('stg_map__cmapcolorfamily') }} AS cf ON c.color_family_id = cf.cmap_color_family_id

LEFT JOIN {{ ref('stg_map__cmapcolorfamilymapping') }} AS cfm ON c.color_family = cfm.color_family_lettering

LEFT JOIN {{ ref('stg_map__cmapcolorhue') }} AS ch ON msc.color_hue_id = ch.color_hue_id

LEFT JOIN {{ ref('stg_map__cmapconstruction') }} AS co ON mb.construction_id = co.construction_id

LEFT JOIN {{ ref('stg_map__cmapcostingchannel') }} AS cc ON mb.costing_channel_id = cc.costing_channel_id

LEFT JOIN {{ ref('stg_map__cmapcustomer') }} AS cu ON mb.customer_id = cu.customer_id

LEFT JOIN {{ ref('stg_map__cmapdenimwashheelmwgroup') }} AS dwhm ON msc.denim_wash_heel_mw_group_id = dwhm.denim_wash_heel_mw_group_id 
    AND mb.style_department_id = dwhm.department_id

LEFT JOIN {{ ref('stg_map__cmapdetail') }} AS dt ON mb.detail_id = dt.detail_id

LEFT JOIN {{ ref('stg_map__cmapdignity') }} AS dg ON mb.dignity_id = dg.dignity_id

LEFT JOIN {{ ref('stg_map__cmapfabricmain') }} AS fm ON mb.fabric_main_id = fm.fabric_main_id

LEFT JOIN {{ ref('stg_map__cmapfabricspecific') }} AS fs ON mb.fabric_specific_id = fs.fabric_specific_id AND mb.style_department_id = fs.department_id

LEFT JOIN {{ ref('stg_map__cmapfranchise') }} AS fr ON mb.franchise_id = COALESCE(fr.franchise_id, 'NA') AND mb.style_department_id = fr.department_id

LEFT JOIN {{ ref('stg_map__cmaphem') }} AS h ON mb.hem_id = h.hem_id AND mb.style_department_id = h.department_id

LEFT JOIN {{ ref('stg_map__cmaplabel') }} AS lb ON mb.label_id = lb.label_id

LEFT JOIN {{ ref('stg_map__cmaplongevity') }} AS lo ON msc.longevity_id = lo.longevity_id

LEFT JOIN {{ ref('stg_map__cmapmerchfit') }} AS mf ON mb.merchfit_id = mf.merchfit_id AND mb.style_department_id = mf.department_id

LEFT JOIN {{ ref('stg_map__cmapnecklinerise') }} AS nr ON mb.neck_line_rise_id = nr.neck_line_rise_id AND mb.style_department_id = nr.department_id

LEFT JOIN {{ ref('stg_map__cmapoccasion') }} AS oc ON mb.occasion_id = oc.occasion_id

LEFT JOIN {{ ref('stg_map__cmappattern') }} AS pt ON mb.pattern_id = pt.pattern_id

LEFT JOIN {{ ref('stg_map__cmappricepoint') }} AS pp ON mwbpa.price_point_id = pp.price_point_id

LEFT JOIN {{ ref('stg_map__cmaprollout') }} AS dro ON mwbmd.direct_rollout_id = dro.rollout_id

LEFT JOIN {{ ref('stg_map__cmaprollout') }} AS rro ON mwbmd.retail_rollout_id = rro.rollout_id

LEFT JOIN {{ ref('stg_map__cmapseason') }} AS ssn ON mwbmd.season_id = ssn.season_id

LEFT JOIN {{ ref('stg_map__cmapshipmode') }} AS sm ON mwbpa.ship_mode_id = sm.ship_mode_id

LEFT JOIN {{ ref('stg_map__cmapsilhouette') }} AS sil ON mb.silhouette_id = sil.silhouette_id AND mb.style_department_id = sil.department_id

LEFT JOIN {{ ref('stg_map__cmapsleevefitbox') }} AS sfb ON mb.sleeve_fit_box_id = sfb.sleeve_fit_box_id AND mb.style_department_id = sfb.department_id

LEFT JOIN {{ ref('stg_map__cmapstretch') }} AS st ON mb.stretch_id = st.stretch_id

LEFT JOIN {{ ref('stg_map__cmapsustainability') }} AS sus ON mb.sustainability_id = sus.sustainability_id

LEFT JOIN {{ ref('stg_map__cmapstoredirective') }} AS sd ON msc.store_directive_id = sd.store_directive_id

LEFT JOIN {{ ref('stg_map__cmapbigideas') }} AS bi ON msc.big_idea_id = bi.big_idea_id

LEFT JOIN {{ ref('stg_map__cmapwaist') }} AS w ON mb.waist_id = w.waist_id AND mb.style_department_id = w.department_id

LEFT JOIN {{ ref('stg_map__cmapcharitable') }} AS cha ON mb.charitable_id = cha.charitable_id

LEFT JOIN {{ ref('stg_map__cmapextendedsizetype') }} AS ext ON mb.extended_size_type_id = ext.extended_size_type_id

with source as (

    select * from {{ source('mw_map', 'mapstyle') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['styleid']) }} AS pk,
        styleid as style_id,
        stylecode as style_code,
        styledescription as style_description,
        basestylecode as base_style_code,
        priceposition as price_position,
        basestyleid as base_style_id,
        bodylengthid as body_length_id,
        departmentid as department_id,
        constructionid as construction_id,
        customerid as customer_id,
        detailid as detail_id,
        dignityid as dignity_id,
        fabricmainid as fabric_main_id,
        fabricspecificid as fabric_specific_id,
        franchiseid as franchise_id,
        hemid as hem_id,
        labelid as label_id,
        merchfitid as merchfit_id,
        necklineriseid as neck_line_rise_id,
        patternid as pattern_id,
        occasionid as occasion_id,
        silhouetteid as silhouette_id,
        sleevefitboxid as sleeve_fit_box_id,
        strechid as stretch_id,
        sustainabilityid as sustainability_id,
        waistid as waist_id,
        charitableid as charitable_id,
        extendedsizetypeid as extended_size_type_id
    from source

)

select * from renamed
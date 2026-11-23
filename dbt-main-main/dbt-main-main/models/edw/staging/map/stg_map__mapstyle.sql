with source as (

    select * from {{ source('map', 'mapstyle') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['styleid']) }} AS pk,
        styleid as style_id,
        trim(stylecode) as style_code, --to remove whitespaces & preventing downstream mismatches in control report
        trim(styledescription) as style_description,
        trim(basestylecode) as base_style_code,
        trim(priceposition) as price_position,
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
        extendedsizetypeid as extended_size_type_id,
        trim(giftboxoptioncode) as gift_box_option_code,
        trim(hemoptioncode) as hem_option_code,
        trim(knitwovenoptioncode) as knit_woven_option_code,
        trim(retailtickettype) as retail_ticket_type,
        trim(factorytickettype) as factory_ticket_type,
        trim(technicaldescline1) as technical_desc_line_1,
        trim(technicaldescline2) as technical_desc_line_2,
        trim(technicaldescline3) as technical_desc_line_3,
        trim(technicaldescline4) as technical_desc_line_4,
        trim(technicaldescline5) as technical_desc_line_5,
        weboccasionid as web_occasion_id,
        websilhouette3id as web_silhouette_3_id,
        newrepeatid as new_repeat_id
    from source

)

select * from renamed

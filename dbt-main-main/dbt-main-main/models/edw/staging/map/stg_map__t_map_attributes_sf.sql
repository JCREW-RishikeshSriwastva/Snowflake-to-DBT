with source as (    select
        {{ dbt_utils.generate_surrogate_key(['stylekey', 'colorkey']) }} AS pk,
        stylekey as style_key,
        colorkey as color_key,
        sizeset as size_set,
        giftboxoption as gift_box_option,
        hemoption as hem_option,
        knitwovenoption as knit_woven_option,
        retailtickettype as retail_ticket_type,
        factorytickettype as factory_ticket_type,
        technicaldescline1 as technical_desc_line_1,
        technicaldescline2 as technical_desc_line_2,
        technicaldescline3 as technical_desc_line_3,
        technicaldescline4 as technical_desc_line_4,
        technicaldescline5 as technical_desc_line_5,
        weboccasion as web_occasion,
        websilhouette3 as web_silhouette_3,
        newrepeat as new_repeat,
        scope as scope,
        top40customgroup as top_40_custom_group,
        sapseasoncode as sap_season_code
    from {{ source('edw', 't_map_attributes_sf') }}
    -- 7/1/25: PR 326, this qualify should be removed once code at source is fixed
    qualify row_number() over (partition by stylekey, colorkey order by sizeset) = 1
)

select * from source

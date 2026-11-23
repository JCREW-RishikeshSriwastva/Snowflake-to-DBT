with source as (

    select *
    from {{ source('edw', 't_map_attributes_period') }}

),

renamed as (

    select
        stylekey                as style_key,
        colorkey                as color_key,
        periodname              as period_name,
        customgroup             as custom_group,
        customattribute1        as custom_attribute_1,
        customattribute2        as custom_attribute_2,
        customattribute3        as custom_attribute_3,
        customattribute4        as custom_attribute_4,
        marketing               as marketing_strategy,
        lifestyle               as lifestyle_assortment,
        climateassortmentchange as climate_assortment_change,
        bigidea                 as big_idea,
        directrolloutcode       as direct_rollout_code,
        retailrolloutcode       as retail_rollout_code
    from source

)

select * from renamed

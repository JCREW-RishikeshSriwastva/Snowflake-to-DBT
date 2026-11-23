with source as (

    select * from {{ source('map', 'merworkingsetbaseextnmasterdata') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['periodid', 'workingsetid']) }} AS pk,
        periodid as period_id,
        workingsetid as working_set_id,
        assignedtostyleid as assigned_to_style_id,
        assignedstylecolorid as assigned_style_color_id,
        colorid as color_id,
        costingchannelid as costing_channel_id,
        plmstagingid as plm_staging_id,
        plmproductnumber as plm_product_number,
        plmcolorwaynumber as plm_color_way_number,
        dropped
    from source

)

select * from renamed

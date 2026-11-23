with source as (

    select * from {{ source('map', 'cmapfabricmain') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['fabricmainid']) }} AS pk,
        fabricmainid as fabric_main_id,
        fabricmain as fabric_main
    from source

)

select * from renamed

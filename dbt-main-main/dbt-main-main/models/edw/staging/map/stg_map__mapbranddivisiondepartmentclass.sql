with source as (

    select * from {{ source('map', 'mapbranddivisiondepartmentclass') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['classid']) }} AS pk,
        classid as class_id,
        classcode as class_code,
        classname as class_name
    from source

)

select * from renamed

with source as (

    select * from {{ source('map', 'mapbranddivisiondepartmentclasssubclass') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['subclassid']) }} AS pk,
        subclassid as subclass_id,
        subclasscode as subclass_code,
        subclassname as subclass_name
    from source

)

select * from renamed

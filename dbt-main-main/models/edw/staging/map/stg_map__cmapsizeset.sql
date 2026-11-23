with source as (

    select * from {{ source('map', 'cmapsizeset') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['sizesetid']) }} AS pk,
        sizesetid as size_set_id,
        sizeset as size_set,
        departmentid as department_id,
        extendedsizetypeid as extended_size_type_id
    from source

)

select * from renamed

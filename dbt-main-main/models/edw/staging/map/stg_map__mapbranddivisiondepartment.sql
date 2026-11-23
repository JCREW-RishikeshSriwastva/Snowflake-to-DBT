with source as (

    select * from {{ source('map', 'mapbranddivisiondepartment') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['brandid', 'departmentid', 'divisionid']) }} AS pk,
        brandid as brand_id,
        departmentid as department_id,
        divisionid as division_id,
        departmentcode as department_code,
        departmentname as department_name
    from source

)

select * from renamed

with source as (

    select * from {{ source('map', 'cmapfabricspecific') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['fabricspecificid', 'departmentid']) }} AS pk,
        fabricspecificid as fabric_specific_id,
        departmentid as department_id,
        fabricspecific as fabric_specific
    from source

)

select * from renamed

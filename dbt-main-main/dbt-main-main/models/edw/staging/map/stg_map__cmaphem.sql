with source as (

    select * from {{ source('map', 'cmaphem') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['hemid', 'departmentid']) }} AS pk,
        hemid as hem_id,
        departmentid as department_id,
        hem as hem
    from source

)

select * from renamed

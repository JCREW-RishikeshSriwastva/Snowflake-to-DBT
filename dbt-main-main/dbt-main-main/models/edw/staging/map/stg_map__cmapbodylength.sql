with source as (

    select * from {{ source('map', 'cmapbodylength') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['bodylengthid', 'departmentid']) }} AS pk,
        bodylengthid as body_length_id,
        departmentid as department_id,
        bodylength as body_length
    from source

)

select * from renamed

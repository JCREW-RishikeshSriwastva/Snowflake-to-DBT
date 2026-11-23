with source as (

    select * from {{ source('map', 'cmapwaist') }}

),

renamed as (

    select
    {{ dbt_utils.generate_surrogate_key(['departmentid','waistid']) }} AS pk,
        departmentid as department_id,
        waistid as waist_id,
        waist
    from source

)

select * from renamed

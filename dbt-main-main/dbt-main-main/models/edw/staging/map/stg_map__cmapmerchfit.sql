with source as (

    select * from {{ source('map', 'cmapmerchfit') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['merchfitid', 'departmentid']) }} AS pk,
        merchfitid as merchfit_id,
        departmentid as department_id,
        merchfit as merchfit
    from source

)

select * from renamed

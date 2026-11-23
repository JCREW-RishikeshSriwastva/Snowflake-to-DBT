with source as (

    select * from {{ source('map', 'cmapfranchise') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['franchiseid', 'departmentid']) }} AS pk,
        franchiseid as franchise_id,
        departmentid as department_id,
        franchise as franchise
    from source

)

select * from renamed

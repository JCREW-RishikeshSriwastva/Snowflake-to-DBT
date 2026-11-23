with source as (

    select * from {{ source('map', 'cmapdenimwashheelmwgroup') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['denimwashheelmwgroupid', 'departmentid']) }} AS pk,
        denimwashheelmwgroupid as denim_wash_heel_mw_group_id,
        departmentid as department_id,
        denimwashheelmwgroup as denim_wash_heel_mw_group
    from source

)

select * from renamed

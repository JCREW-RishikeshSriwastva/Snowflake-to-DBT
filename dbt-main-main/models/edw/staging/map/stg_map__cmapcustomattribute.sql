with source as (

    select * from {{ source('map', 'cmapcustomattribute') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['customattributeid']) }} AS pk,
        customattributeid as custom_attribute_id,
        departmentid as department_id,
        periodid as period_id,
        customattributeno as custom_attribute_no,
        customattribute as custom_attribute

    from source

)

select * from renamed

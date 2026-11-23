with source as (

    select * from {{ source('map', 'cmapnecklinerise') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['departmentid','necklineriseid']) }} AS pk,
        departmentid as department_id,
        necklineriseid as neck_line_rise_id,
        necklinerise as neck_line_rise

    from source

)

select * from renamed

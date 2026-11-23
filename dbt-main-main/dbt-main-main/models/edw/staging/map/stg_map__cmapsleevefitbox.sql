with source as (

    select * from {{ source('map', 'cmapsleevefitbox') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['departmentid','sleevefitboxid']) }} AS pk,
        departmentid as department_id,
        sleevefitboxid as sleeve_fit_box_id,
        sleevefitbox as sleeve_fit_box

    from source

)

select * from renamed

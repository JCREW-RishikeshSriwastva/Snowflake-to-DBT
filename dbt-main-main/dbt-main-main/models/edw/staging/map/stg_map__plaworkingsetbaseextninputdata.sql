with source as (

    select * from {{ source('map', 'plaworkingsetbaseextninputdata') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['periodid', 'workingsetid']) }} AS pk,
        periodid as period_id,
        workingsetid as working_set_id,
        bindbaseworkingsetid as bind_base_working_set_id,
        copiedfromworkingsetid as copied_from_working_set_id,
        departmentid as department_id

    from source

)

select * from renamed

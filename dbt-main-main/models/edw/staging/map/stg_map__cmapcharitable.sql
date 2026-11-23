with source as (

    select * from {{ source('map', 'cmapcharitable') }}

),

renamed as (

    select
    {{ dbt_utils.generate_surrogate_key(['charitableid']) }} AS pk,
        charitableid as charitable_id,
        charitable

    from source

)

select * from renamed

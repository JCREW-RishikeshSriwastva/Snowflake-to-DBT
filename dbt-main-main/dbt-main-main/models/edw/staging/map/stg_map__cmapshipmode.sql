with source as (

    select * from {{ source('map', 'cmapshipmode') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['shipmodeid']) }} AS pk,
        shipmodeid as ship_mode_id,
        shipmodecode as ship_mode_code,
        shipmode as ship_mode

    from source

)

select * from renamed

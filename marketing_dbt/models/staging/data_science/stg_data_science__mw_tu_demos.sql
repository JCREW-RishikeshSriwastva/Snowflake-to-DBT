with source as (

    select * from {{ source('data_science', 'mw_tu_demos') }}

),

renamed as (

    select
        mastercustomerid as mastercustomerid,
        dob as dob,
        gender as gender,
        hhi as hhi,
        marital_status as marital_status
    from source

)

select * from renamed

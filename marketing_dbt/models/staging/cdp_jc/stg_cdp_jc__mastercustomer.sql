with source as (

    select * from {{ source('cdp_jc', 'mastercustomer') }}

),

renamed as (

    select
        id as id,
        mastercustomerid as mastercustomerid,
        customerid as customerid
    from source

)

select * from renamed

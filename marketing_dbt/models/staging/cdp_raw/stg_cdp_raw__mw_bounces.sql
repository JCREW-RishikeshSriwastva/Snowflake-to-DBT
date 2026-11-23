with source as (

    select * from {{ source('cdp_raw', 'mw_bounces') }}

),

renamed as (

    select
        sendid as sendid,
        emailaddress as emailaddress,
        eventdate as eventdate,
        ingested_datetime as ingested_datetime
    from source

)

select * from renamed

with source as (

    select * from {{ source('cdp_raw', 'fa_sendjobs') }}

),

renamed as (

    select
        sendid as sendid,
        emailname as emailname,
        schedtime as schedtime,
        senttime as senttime,
        ingested_datetime as ingested_datetime
    from source

)

select * from renamed

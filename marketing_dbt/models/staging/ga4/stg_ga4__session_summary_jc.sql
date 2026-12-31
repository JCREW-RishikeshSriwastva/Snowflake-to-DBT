with source as (

    select * from {{ source('ga4', 'session_summary_jc') }}

),

renamed as (

    select
        marketing_channel_source as marketing_channel_source
    from source

)

select * from renamed

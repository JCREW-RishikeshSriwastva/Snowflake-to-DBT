with source as (

    select * from {{ source('ga4', 'dim_session_jc') }}

),

renamed as (

    select
        session_key as session_key,
        session_date as session_date,
        session_start as session_start,
        session_end as session_end,
        is_engaged_session as is_engaged_session,
        is_app as is_app,
        geo_city as geo_city,
        geo_metro as geo_metro,
        geo_region as geo_region,
        geo_country as geo_country,
        geo_continent as geo_continent,
        device as device,
        session_source as session_source,
        session_medium as session_medium,
        marketing_channel_source as marketing_channel_source,
        updated_at as updated_at
    from source

)

select * from renamed

with source as (

    select * from {{ source('ga4', 'fact_event_jc') }}

),

renamed as (

    select
        event_key as event_key,
        event_name as event_name,
        event_date as event_date,
        user_id as user_id,
        session_key as session_key,
        platform as platform,
        is_pdp_view as is_pdp_view,
        is_add_to_cart as is_add_to_cart,
        is_add_to_favorite as is_add_to_favorite,
        marketing_channel_source as marketing_channel_source,
        is_app as is_app,
        is_engaged_session as is_engaged_session,
        transaction_id as transaction_id,
        geo_city as geo_city,
        geo_country as geo_country,
        geo_continent as geo_continent,
        geo_region as geo_region,
        geo_metro as geo_metro,
        session_source as session_source,
        session_medium as session_medium,
        updated_at as updated_at
    from source

)

select * from renamed

with source as (

    select * from {{ source('ga4', 'item_performance_jc') }}

),

renamed as (

    select
        material_id as material_id,
        event_date as event_date,
        style_id as style_id,
        units_sold as units_sold,
        revenue as revenue,
        unit_cost as unit_cost,
        cart_additions as cart_additions,
        pdp_views as pdp_views,
        wishlist_adds as wishlist_adds,
        updated_at as updated_at
    from source

)

select * from renamed

with source as (

    select * from {{ source('ga4', 'fact_session_jc') }}

),

renamed as (

    select
        session_key as session_key,
        user_id as user_id,
        session_date as session_date,
        total_page_views as total_page_views,
        login as login,
        welcome as welcome,
        pdp_views as pdp_views,
        search_results_views as search_results_views,
        view_item as view_item,
        select_item as select_item,
        add_to_cart as add_to_cart,
        remove_from_cart as remove_from_cart,
        view_cart as view_cart,
        add_to_favorite as add_to_favorite,
        remove_from_favorite as remove_from_favorite,
        number_of_transactions as number_of_transactions,
        units_sold as units_sold,
        revenue as revenue,
        unit_cost as unit_cost,
        updated_at as updated_at
    from source

)

select * from renamed

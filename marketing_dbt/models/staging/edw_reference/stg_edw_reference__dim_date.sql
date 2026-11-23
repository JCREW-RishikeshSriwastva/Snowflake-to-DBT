with source as (

    select * from {{ source('edw_marketing_analytics', 'dim_date') }}

),

renamed as (

    select
        id as id,
        "Fiscal Year Name" as fiscal_year_name,
        "Fiscal Year" as fiscal_year,
        "Fiscal Quarter Name" as fiscal_quarter_name,
        "Fiscal Quarter" as fiscal_quarter,
        "Fiscal Month" as fiscal_month,
        "Fiscal Week Name" as fiscal_week_name,
        "Fiscal Week" as fiscal_week,
        "Date" as date,
        "Fiscal Day Of Month" as fiscal_day_of_month,
        "Fiscal Year Month" as fiscal_year_month,
        "Fiscal Day Of Week" as fiscal_day_of_week,
        "Fiscal Day Of Quarter" as fiscal_day_of_quarter,
        "Fiscal Day Of Year" as fiscal_day_of_year,
        "Fiscal Month Name" as fiscal_month_name,
        "Last Year Id" as last_year_id,
        "Last Year Date" as last_year_date,
        "Last Year Unshifted Id" as last_year_unshifted_id,
        "Calendar Year" as calendar_year,
        "Calendar Month" as calendar_month,
        "Calendar Month Name" as calendar_month_name,
        "Calendar Quarter" as calendar_quarter,
        "Calendar Week" as calendar_week,
        "Calendar Week Name" as calendar_week_name
    from source

)

select * from renamed

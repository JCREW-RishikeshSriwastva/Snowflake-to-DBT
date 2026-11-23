with source as (

    select * from {{ source('edwprd_rpt', 'date_exp') }}

),

renamed as (

    select
        "Date Key" as date_key,
        "Date" as date,
        fy as fy,
        "Year" as year,
        "Season" as season,
        "Period" as period,
        "Month" as month,
        "Week" as week,
        "Day Of Week" as day_of_week,
        "Day" as day,
        "Day Of Year" as day_of_year,
        "LY Date" as ly_date,
        "LY Date Key" as ly_date_key,
        "LY Shift Date Key" as ly_shift_date_key,
        "LLY Shift Date Key" as lly_shift_date_key
    from source

)

select * from renamed

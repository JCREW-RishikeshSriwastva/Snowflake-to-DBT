with source as (

    select * from {{ source('edwprd_data', 'rpt_dim_date_exp') }}

),

renamed as (

    select
        date_key as date_key,
        date as date,
        season as season
    from source

)

select * from renamed

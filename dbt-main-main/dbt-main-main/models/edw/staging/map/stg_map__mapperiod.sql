with source as (

    select * from {{ source('map', 'mapperiod') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['periodid']) }} AS pk,
        periodid as period_id,
        omniworkingsheetquarterid as omni_working_sheet_quarter_id,
        periodname as period_name
    from source

)

select * from renamed

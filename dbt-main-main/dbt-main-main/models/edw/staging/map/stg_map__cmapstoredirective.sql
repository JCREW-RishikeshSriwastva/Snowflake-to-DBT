with source as (

    select * from {{ source('map', 'cmapstoredirective') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['brandid','periodid','storedirectiveid']) }} AS pk,
        brandid as brand_id,
        periodid as period_id,
        storedirectiveid as store_directive_id,
        storedirective as store_directive


    from source

)

select * from renamed

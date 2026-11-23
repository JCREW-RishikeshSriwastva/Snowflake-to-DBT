with source as (

    select * from {{ source('map', 'cmaprollout') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['rolloutid']) }} AS pk,
        rolloutid as rollout_id,
        rollout as rollout,
        rolloutcode as rollout_code
    from source

)

select * from renamed

with source as (

    select * from {{ source('map', 'cmapcostingchannel') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['costingchannelid']) }} AS pk,
        costingchannelid as costing_channel_id,
        costingchannel as costing_channel
    from source

)

select * from renamed

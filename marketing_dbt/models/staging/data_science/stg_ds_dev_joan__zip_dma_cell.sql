with source as (

    select * from {{ source('ds_dev_joan', 'zip_dma_cell') }}

),

renamed as (

    select
        zip as zip,
        dma as dma
    from source

)

select * from renamed

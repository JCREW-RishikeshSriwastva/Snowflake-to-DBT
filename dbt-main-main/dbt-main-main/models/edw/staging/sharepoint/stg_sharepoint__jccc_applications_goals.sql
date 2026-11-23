with 

source as (

    select * from {{ source('src_sharepoint__store_ops', 'jccc_applications_goals') }}

),

renamed as (

    select
        cast(date as date) as date,
        store_number,
        jccc_applications_goals

    from source

)

select * from renamed

with source as (

    select * from {{ source('jccc', 'prd_jccc_identities') }}

),

renamed as (

    select
        record_created_date as record_created_date,
        external_customer_id as external_customer_id,
        identity_type as identity_type,
        identity_value as identity_value
    from source

)

select * from renamed

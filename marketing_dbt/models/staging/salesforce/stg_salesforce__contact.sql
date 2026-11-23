with source as (

    select * from {{ source('salesforce', 'contact') }}

),

renamed as (

    select
        id as id,
        name as name,
        email as email,
        department as department,
        fa_optin_c as fa_optin_c,
        fa_optin_update_date_c as fa_optin_update_date_c,
        jc_optin_c as jc_optin_c,
        jc_optin_update_date_c as jc_optin_update_date_c,
        mw_optin_c as mw_optin_c,
        mw_optin_update_date_c as mw_optin_update_date_c,
        _fivetran_deleted as fivetran_deleted,
        _fivetran_synced as fivetran_synced
    from source
    where coalesce(_fivetran_deleted, false) = false

)

select * from renamed

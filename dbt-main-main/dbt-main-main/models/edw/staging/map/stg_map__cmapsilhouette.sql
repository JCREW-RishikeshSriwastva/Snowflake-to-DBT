with source as (

    select * from {{ source('map', 'cmapsilhouette') }}

),

renamed as (

    select
        {{ dbt_utils.generate_surrogate_key(['departmentid','silhouetteid']) }} AS pk,
        departmentid as department_id,
        silhouetteid as silhouette_id,
        silhouette as silhouette_description

    from source

)

select * from renamed

with source_cte as (
    SELECT *
    FROM {{ source('src_jc_cpr_raw','jc_badgeable_products') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
)
SELECT *
FROM source_cte
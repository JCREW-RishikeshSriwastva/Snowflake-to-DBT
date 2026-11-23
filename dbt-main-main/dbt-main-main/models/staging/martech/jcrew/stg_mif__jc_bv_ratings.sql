with source_cte as (
    SELECT *
    FROM {{ source('src_jc_mif_raw','pers_bv_product_ratings') }}
    WHERE (_FIVETRAN_DELETED is null OR _FIVETRAN_DELETED = FALSE)
    qualify row_number() over (partition by product_code order by load_dt desc ) = 1
)

SELECT *
FROM source_cte
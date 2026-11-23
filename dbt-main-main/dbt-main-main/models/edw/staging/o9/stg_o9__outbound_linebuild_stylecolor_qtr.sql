with source as (

    select *
    from {{ source('o9', 'outbound_linebuild_stylecolor_qtr') }}

),

renamed as (

    -- Source is append-only (each O9 push retained). Keep latest export only so staging
    -- grain stays one row per basestyle + color_code + period. Cross-period rollup
    -- (MAX of week fields) is intentionally left to int_zebra_outbound__join_product_attributes.
    select
        basestyle      as basestyle_id,
        color_code,
        period,
        direct_start_week,
        stores_start_week,
        direct_end_week,
        stores_end_week,
        exported_time
    from source
    qualify row_number() over (
        partition by basestyle, color_code, period
        order by exported_time desc
    ) = 1

)

select * from renamed

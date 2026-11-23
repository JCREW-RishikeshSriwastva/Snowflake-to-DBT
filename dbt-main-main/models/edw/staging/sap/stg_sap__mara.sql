WITH source AS (
    SELECT * FROM {{ source('sap', 'mara_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['matnr', 'mandt']) }} AS pk,
        ean11 AS eanupc,
        LPAD(NULLIF(ean11,''), 12, '0') as eanupc_padded,
        saiso AS season_code,
        NULLIF(color,'') AS color_code,
        mandt AS client_id,
        NULLIF(matnr,'') AS material_id,
        attyp AS material_category,
        NULLIF(pmata,'') AS parent_material_id,
        NULLIF(gennr,'') AS prepack_generic_material_id,
        TRY_CAST(saisj AS INTEGER) AS season_year, -- check this
        CASE
            WHEN LEFT(matkl, 1) IN ('A', 'L', 'H') THEN '01'
            WHEN LEFT(matkl, 1) IN ('B', 'C', 'D', 'E') THEN '02'
            WHEN LEFT(matkl, 1) IN ('P', 'S', 'I', 'M') THEN '03'
            ELSE '00'
        END AS merch_categorization_subclass,
        -- below columns are added as part of tproduct work
        meins	as	base_uom,
        ersda	as	created_at_date,
        ernam   as  created_by,
        spart	as	product_division,
        ean11	as	trade_item_id,
        mbrsh	as	industry_sector,
        matkl	as	material_group_code,
        NULLIF(satnr,'')	as	style_material_id,
        gewei	as	weight_unit,
        fabric	as	fabric,
        group_silhouette	as	group_silhouette,
        silhouette	as	silhouette,
        NULLIF(size1,'')	as	size,
        comp_price	as	comp_price,
        treatement	as	treatment,
        NULLIF(prod_devlop_num,'')	as	product_development_id,
        ntgew	as	net_weight,
        NULLIF(prdha,'')	as	product_hierarchy,
        NULLIF(bwvor,'')	as	procurement_rule,
        NULLIF(thing1,'')	as	season_factory,
        mtpos_mara	as	item_category_group,
        mtart as material_type,
        brgew as gross_weight,
        NULLIF(bwscl,'') as source_of_supply,
        extended_size,
        NULLIF(plgtp,'') as price_band_category,
        {{general_indicator_flag('basic')}} as is_basic,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns

WITH 
    source AS (
        SELECT 
            {{ dbt_utils.star(from=source('edw', 't_pricing')) }}
        FROM {{ source('edw', 't_pricing') }}
    )

SELECT
	COALESCE(salesorg, '') AS sales_organization,
	COALESCE(distr_chan, '') AS distribution_channel,
	COALESCE(material, '') AS material_id,
	TRY_TO_DATE(validfrom, 'YYYYMMDD') AS valid_from,
	TRY_TO_DATE(validto, 'YYYYMMDD') AS valid_to,
	COALESCE(knart, '') AS condition_type,
	COALESCE(zmkdnstat, '') AS markdown_status,
	COALESCE(zvmsta, '') AS markdown_status_code,
	COALESCE(zzpmatn, '') AS pricing_reference_material_id,
	COALESCE(rt_confmat, '') AS style_material_id,
	COALESCE(matl_cat, '') AS material_category,
	COALESCE(currency, '') AS currency,
    COALESCE(amount, 0) AS amount,
	update_ts AS updated_at
FROM source 
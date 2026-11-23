SELECT
    factory_id,
    factory_name,
    NULLIF(mid_code, '') AS mid_code,
    NULLIF(mid_factory_name, '') AS mid_factory_name,
    NULLIF(address, '') AS address,
    NULLIF(city, '') AS city,
    NULLIF(province, '') AS province,
    NULLIF(postal_code, '') AS postal_code,
    NULLIF(country_name, '') AS country_name,
    NULLIF(factory_status, '') AS factory_status,
    CURRENT_TIMESTAMP() AS updated_at
FROM {{ ref('zfactory') }}
WHERE object_version = 'A'

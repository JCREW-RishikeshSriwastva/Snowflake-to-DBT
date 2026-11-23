SELECT
    {{ dbt_utils.star(from=ref('stg_cdp_original_jc__organizationsummary')) }}
FROM {{ ref('stg_cdp_original_jc__organizationsummary') }}
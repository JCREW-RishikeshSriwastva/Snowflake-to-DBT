SELECT
    {{ dbt_utils.star(from=ref('stg_cdp_original_mw__c_customerappend')) }}
FROM {{ ref('stg_cdp_original_mw__c_customerappend') }}
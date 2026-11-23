{{
    config(
        materialized='view',
        enabled = false
    )
}}

{% set old_ecom_traffic %}

     SELECT 
        {{ get_distribution_channel_brand('distribution_channel') }} as old_brand,
        date(start_date) as old_traffic_date,
        sum(traffic_out) as old_traffic_count,        
        {{ dbt_utils.generate_surrogate_key(['old_brand','old_traffic_date']) }} as pk

    FROM {{ ref('stg_edw__t_traffic') }}
    WHERE distribution_channel in('I0','I4','I6')
    GROUP BY ALL

{% endset %}

{% set new_ecom_traffic %}

    SELECT
        brand as new_brand,
        date(traffic_date) as new_traffic_date,
        sum(traffic_count) as new_traffic_count,        
        {{ dbt_utils.generate_surrogate_key(['new_brand','new_traffic_date']) }} as pk

    FROM {{ ref('ecom_traffic') }}
    GROUP BY ALL 
    --HAVING new_traffic_date < '20220129'

{% endset %}

{{ 
    audit_helper.compare_queries(
        a_query=old_ecom_traffic,
        b_query=new_ecom_traffic,
        primary_key = "pk",
        summarize = true
    )
}}
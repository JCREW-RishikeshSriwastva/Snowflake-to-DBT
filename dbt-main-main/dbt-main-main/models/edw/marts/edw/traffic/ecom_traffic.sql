{{
    config(
        materialized = 'incremental',
        unique_key = 'traffic_pk',
        incremental_strategy = 'merge'
    )
}}

-- Fetching ecomm traffic from consolidated int model of Universal Analytics (UA) data
WITH 
ecomm_traffic_ua AS(
    SELECT 
        traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        traffic_count,
        'GA' as traffic_source,
        updated_at
    FROM {{ ref('int_ga360__consolidate_ua_ecom_traffic') }}
),

-- Fetching ecomm traffic from consolidated int model of GA4 data 
ecomm_traffic_ga4 AS(
    SELECT 
        traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        traffic_count,
        'GA' as traffic_source,
        updated_at
    FROM {{ ref('int_ga360__consolidate_ga4_ecom_traffic') }}
),

-- Fetching ecomm traffic historical information from legacy t_traffic
ecomm_traffic_historical AS(
    SELECT 
        {{ get_distribution_channel_brand('distribution_channel') }} as brand,
        start_date as traffic_date,
        'Web' as traffic_platform, --hardcoding Web for legacy data to maintain uniformity with new data
        sum(ecom_traffic_count) as traffic_count,
        't_traffic' as traffic_source,
        {{ dbt_utils.generate_surrogate_key(['brand','traffic_date','traffic_platform']) }} as traffic_pk,
        updated_at
    FROM {{ ref('stg_edw__t_traffic') }}
    WHERE start_date < '2023-01-29' --This date is the first day of FY'22 wo we are fetching data prior to it
    AND distribution_channel in('I0','I4','I6') --distribution channel for direct data
    GROUP BY ALL -- need to group as traffic for the same date is scattered in different rows in legacy data

),

--Combining everything together such that historical is added only on 1st run and not ion incremental runs
traffic_consolidated AS(
    SELECT * FROM ecomm_traffic_ua
    UNION ALL
    SELECT * FROM ecomm_traffic_ga4
     {% if not is_incremental() %}
    UNION ALL
    SELECT 
            traffic_pk,
            brand,
            traffic_date,
            traffic_platform,
            traffic_count,
            traffic_source,
            updated_at 
    
    FROM ecomm_traffic_historical
    {% endif %}

)

select * from traffic_consolidated
{% snapshot snapshot__dim_vendor %}

{{
    config(
      unique_key= 'vendor_key',
      strategy= 'check',
      check_cols = 'all'
    )
}}

SELECT 
    {{ dbt_utils.star(from=ref('dim_vendor')) }} 
FROM {{ ref('dim_vendor') }}

{% endsnapshot %}

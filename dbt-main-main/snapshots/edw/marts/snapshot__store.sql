{% snapshot snapshot__store %}

{{
    config(
      unique_key= 'store_number',
      strategy= 'check',
      check_cols = 'all'
    )
}}

SELECT 
    {{ dbt_utils.star(from=ref('store')) }} 
FROM {{ ref('store') }}

{% endsnapshot %}
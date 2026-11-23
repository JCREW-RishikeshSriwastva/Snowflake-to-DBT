{% snapshot snapshot__dim_location %}

{{
    config(
      unique_key= 'location_key',
      strategy= 'check',
      check_cols = 'all'
    )
}}

SELECT * FROM {{ ref('dim_location') }}

{% endsnapshot %}
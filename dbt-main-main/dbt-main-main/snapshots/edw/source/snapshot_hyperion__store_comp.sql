{% snapshot snapshot_hyperion__store_comp %}

{{
    config(
      unique_key= 'pk',
      strategy= 'check',
      check_cols= ['ac_comp_flag', 'data_load_cube_name', 'period_day', 'point_of_view']
    )
}}

SELECT  
    {{ dbt_utils.generate_surrogate_key(['ac_comp_flag','data_load_cube_name','period_day','point_of_view']) }} AS pk,
    * 
FROM {{ source('src_hyperion', 'store_comp') }}

{% endsnapshot %}

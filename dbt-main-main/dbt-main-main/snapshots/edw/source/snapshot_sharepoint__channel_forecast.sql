{% snapshot snapshot_sharepoint__channel_forecast %}

{{
    config(
      unique_key= 'pk',
      strategy= 'timestamp',
      updated_at= '_fivetran_synced'
    )
}}

SELECT  
    {{ dbt_utils.generate_surrogate_key(['date','channel','version']) }} AS pk,
   *
   FROM {{ source('src_sharepoint_pbi', 'channel_forecast') }}

{% endsnapshot %}
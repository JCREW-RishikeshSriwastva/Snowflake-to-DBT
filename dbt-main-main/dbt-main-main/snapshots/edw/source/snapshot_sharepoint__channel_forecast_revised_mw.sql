{% snapshot snapshot_sharepoint__channel_forecast_revised_mw %}
{{
    config( 
      unique_key='pk',
      strategy='timestamp',
      updated_at= '_FIVETRAN_SYNCED',
    )
}}


 select  
  {{ dbt_utils.generate_surrogate_key(['DATE', 'DISTRIBUTION_CHANNEL']) }} as pk,
    * from {{ source('src_sharepoint_pbi', 'channel_forecast_revised_mw') }}

  

{% endsnapshot %}

{% snapshot snapshot_sharepoint__store_forecast_jc %}
{{
    config(
      unique_key='pk',
      strategy='timestamp',
      updated_at= '_FIVETRAN_SYNCED',
    )
}}
 
with cst as
(
    select {{ dbt_utils.generate_surrogate_key(['DATE', 'STORE','IP_SS']) }} as pk,
    *
    from
    {{ source('src_sharepoint_finance','store_forecast_jc') }}
)

select * from cst
 
 
{% endsnapshot %}
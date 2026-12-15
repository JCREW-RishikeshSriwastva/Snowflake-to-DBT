{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='session_date_id',
        on_schema_change='append_new_columns'
    )
}}

select *
from {{ ref('int_ga4_cart_views__enriched') }}
{% if is_incremental() %}
where session_date_id >= {{ ga4_reload_start_date_id() }}
{% endif %}

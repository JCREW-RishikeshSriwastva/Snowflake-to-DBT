{% if target.name == 'prod' and var('jc_business_refresh_status_enabled', false) %}
    {% set refresh_status_sql %}
        merge into EDW_MARKETING_PRD.RPT.MARKETING_TABLE_REFRESH_STATUS as target_status
        using (select 'JC_AGG_DATA_PW' as table_name, current_timestamp() as last_altered) as refresh
            on target_status.table_name = refresh.table_name
        when matched then update set last_altered = refresh.last_altered
        when not matched then insert (table_name, last_altered)
            values (refresh.table_name, refresh.last_altered)
    {% endset %}
    {{ config(post_hook=refresh_status_sql) }}
{% endif %}

select *
from {{ ref('int_business_monthly_prior_week_jc__summarized') }}

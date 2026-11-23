WITH legacy AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['calday', 'distr_chan']) }} as pk,
        distr_chan,
        zversion,
        cast(zeffefpo as integer) as zeffefpo,
        TO_DATE(TO_CHAR(calday), 'YYYYMMDD') AS calday
    FROM edw.analytics.t_forecast_rev_day

),

dbt_fc_rev_day AS (
    SELECT
        pk,
        forecast_date,
        distribution_channel,
        version,
        cast(day_break as integer) as day_break
    FROM {{ ref('channel_forecast_revised') }}
)

SELECT lg.* rename pk as history_pk,dbt.* 
FROM legacy AS lg
LEFT OUTER JOIN dbt_fc_rev_day AS dbt
-- left join because we can only check records from legacy
    ON lg.pk=dbt.pk
        
WHERE

    dbt.pk IS NULL
    OR lg.zeffefpo <> day_break
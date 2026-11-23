{{ 
    config(
        materialized='view',
        enabled=false)
 }}

WITH legacy AS (

    SELECT

        plant,
        SUM(ztraffic) AS traffic_total,
        SUM(ztra_pos) AS exit_total,
        SUM(ztra_pos1) AS enter_total,
        DATE(calday, 'YYYYMMDD') AS calday

    FROM edw.analytics.t_traffic

    WHERE plant NOT IN ('9302', '9102', '6RL')

    GROUP BY plant, calday

),

total_traffic AS (

    SELECT

        start_date,
        location_code,
        SUM(traffic_count) AS traffic_total,
        SUM(exit_count) AS exit_total,
        SUM(enter_count) AS enter_total

    FROM {{ ref('mrt_total_traffic') }}

    GROUP BY location_code, start_date
)

SELECT

    v2.location_code,
    v2.start_date,

    v1.traffic_total AS legacy_traffic_total,
    v2.traffic_total,

    v1.exit_total AS legacy_exit_total,
    v2.exit_total,

    v1.enter_total AS legacy_enter_total,
    v2.enter_total

FROM legacy AS v1

LEFT OUTER JOIN total_traffic AS v2
    ON v1.plant = v2.location_code
        AND v1.calday = v2.start_date

WHERE v1.traffic_total != v2.traffic_total
    AND v1.enter_total != v2.enter_total
    AND v1.exit_total != v2.exit_total
    -- aceptable deviation
    AND ABS(v1.traffic_total - v2.traffic_total) >= 10

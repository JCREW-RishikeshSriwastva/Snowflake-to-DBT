WITH latest_punch_record AS (

    SELECT
        calday,
        rt_salesno,
        zpch_sft,
        COALESCE(
            ZSCH_MHSH,
            ZPCH_HSH
        ) AS unique_record_id,
        MAX(ztrn_time) AS latest_ztrn_time
    FROM
        {{ ref('t_dayforce') }}
    WHERE
        zpch_sft IN (
            'MEAL',
            'BREAK'
        )
    GROUP BY
        ALL
    UNION ALL
    SELECT
        calday,
        rt_salesno,
        zpch_sft,
        COALESCE(
            ZSCH_HSH,
            ZPCH_HSH
        ) AS unique_record_id,
        MAX(ztrn_time) AS latest_ztrn_time
    FROM
        {{ ref('t_dayforce') }}
    WHERE
        ZPCH_SFT = 'SHIFT'
    GROUP BY
        ALL
    UNION ALL
    SELECT
        calday,
        rt_salesno,
        zpch_sft,
        ZPCH_HSH AS unique_record_id,
        MAX(ztrn_time) AS latest_ztrn_time
    FROM
        {{ ref('t_dayforce') }}
    WHERE
        ZPCH_SFT = 'TRANSFER'
    GROUP BY
        ALL
),
labor_hours_by_hour AS (
    SELECT
        h."24 Hour" AS "Operating Hour",
        d.calday,
        d.plant,
        d.rt_salesno,
        d.ZPCH_SFT AS "Shift/Meal",
        zpch_dst AS "Punch Start Date",
        zpch_tst AS "Punch Start Time",
        LEFT(
            "Punch Start Time",
            2
        ) AS "Punch Start Hour",
        LEFT(RIGHT("Punch Start Time", 4), 2) AS "Punch Start Minute",
        zpch_ded AS "Punch End Date",
        CASE
            WHEN zpch_ted = '000000' THEN '236000'
            ELSE zpch_ted
        END AS "Punch End Time",
        LEFT(
            "Punch End Time",
            2
        ) AS "Punch End Hour",
        LEFT(RIGHT("Punch End Time", 4), 2) AS "Punch End Minute",
        CASE
            WHEN "Punch Start Hour" = "Operating Hour"
            AND "Punch End Hour" > "Operating Hour" THEN div0(
                60 - "Punch Start Minute",
                60
            )
            WHEN "Punch Start Hour" < "Operating Hour"
            AND "Punch End Hour" = "Operating Hour" THEN div0(
                "Punch End Minute",
                60
            )
            WHEN "Operating Hour" = "Punch Start Hour"
            AND "Operating Hour" = "Punch End Hour" THEN div0(
                "Punch End Minute" - "Punch Start Minute",
                60
            )
            WHEN "Operating Hour" > "Punch Start Hour"
            AND "Operating Hour" < "Punch End Hour" THEN 1
            ELSE 0
        END AS "Hour Flag",
        H."Hour Sort",
        H."Time Key",
        zefname,
        zelname
    FROM
        {{ ref('hour') }} H 
        FULL OUTER JOIN {{ ref('t_dayforce') }} D
        ON H."24 Hour" BETWEEN LEFT(
            zpch_tst,
            2
        )
        AND LEFT(
            CASE
                WHEN zpch_ted = '000000' THEN '236000'
                ELSE zpch_ted
            END,
            2
        )
        JOIN latest_punch_record p
        ON d.calday = p.calday
        AND d.rt_salesno = p.rt_salesno
        AND d.zpch_sft = p.zpch_sft
        AND p.latest_ztrn_time = d.ztrn_time
        AND p.unique_record_id = CASE
            WHEN d.zpch_sft = 'SHIFT' THEN COALESCE(
                ZSCH_HSH,
                ZPCH_HSH
            )
            WHEN d.zpch_sft IN (
                'MEAL',
                'BREAK'
            ) THEN COALESCE(
                ZSCH_MHSH,
                ZPCH_HSH
            )
            WHEN D.ZPCH_SFT = 'TRANSFER' THEN ZPCH_HSH
        END
    GROUP BY
        ALL
    ORDER BY
        "Hour Sort",
        CALDAY
),
transfer_hours AS (
    SELECT
        "Operating Hour",
        calday,
        plant,
        rt_salesno,
        "Punch Start Hour",
        "Punch Start Minute",
        "Punch End Hour",
        "Punch End Minute",
        "Hour Flag",
        "Hour Sort",
        "Time Key",
        zefname,
        zelname
    FROM
        labor_hours_by_hour
    WHERE
        UPPER("Shift/Meal") = 'TRANSFER'
),
meal_hours AS (
    SELECT
        "Operating Hour",
        calday,
        plant,
        rt_salesno,
        "Punch Start Hour",
        "Punch Start Minute",
        "Punch End Hour",
        "Punch End Minute",
        "Hour Flag"
    FROM
        labor_hours_by_hour
    WHERE
        UPPER("Shift/Meal") = 'MEAL'
),
meal_hours_to_exclude AS (
    SELECT
        t.calday,
        t.plant,
        t.rt_salesno,
        t."Operating Hour",
        CASE
            WHEN m."Punch Start Minute" IS NULL
            AND m."Punch End Minute" IS NULL THEN 0
            WHEN t."Punch Start Hour" < m."Punch Start Hour"
            AND t."Punch End Hour" > m."Punch End Hour" THEN m."Hour Flag"
            WHEN T."Punch Start Minute" BETWEEN M."Punch Start Minute"
            AND M."Punch End Minute"
            AND m."Hour Flag" > 0 THEN div0(
                M."Punch End Minute" - T."Punch Start Minute",
                60
            )
            WHEN (
                T."Punch Start Minute" <= M."Punch Start Minute"
                AND T."Punch End Minute" >= M."Punch End Minute"
            )
            OR (
                M."Punch Start Minute" > T."Punch End Minute"
            ) THEN m."Hour Flag"
        END AS meal_hours_to_ignore,
        t."Hour Sort",
        t."Time Key",
        t.zefname,
        t.zelname
    FROM
        transfer_hours T
        LEFT JOIN meal_hours M
        ON T."Operating Hour" = M."Operating Hour"
        AND T.CALDAY = M.CALDAY
        AND T.PLANT = M.PLANT
        AND T.RT_SALESNO = M.RT_SALESNO
    WHERE
        meal_hours_to_ignore <> 0
),
munged_labor_hours AS (
    SELECT
        h."24 Hour" AS "Operating Hour",
        d.calday,
        d.plant,
        d.rt_salesno,
        d.ZPCH_SFT AS "Shift/Meal",
        zpch_dst AS "Punch Start Date",
        zpch_tst AS "Punch Start Time",
        LEFT(
            "Punch Start Time",
            2
        ) AS "Punch Start Hour",
        LEFT(RIGHT("Punch Start Time", 4), 2) AS "Punch Start Minute",
        zpch_ded AS "Punch End Date",
        CASE
            WHEN zpch_ted = '000000' THEN '236000'
            ELSE zpch_ted
        END AS "Punch End Time",
        LEFT(
            "Punch End Time",
            2
        ) AS "Punch End Hour",
        LEFT(RIGHT("Punch End Time", 4), 2) AS "Punch End Minute",
        CASE
            WHEN "Punch Start Hour" = "Operating Hour"
            AND "Punch End Hour" > "Operating Hour" THEN div0(
                60 - "Punch Start Minute",
                60
            )
            WHEN "Punch Start Hour" < "Operating Hour"
            AND "Punch End Hour" = "Operating Hour" THEN div0(
                "Punch End Minute",
                60
            )
            WHEN "Operating Hour" = "Punch Start Hour"
            AND "Operating Hour" = "Punch End Hour" THEN div0(
                "Punch End Minute" - "Punch Start Minute",
                60
            )
            WHEN "Operating Hour" > "Punch Start Hour"
            AND "Operating Hour" < "Punch End Hour" THEN 1
            ELSE 0
        END AS "Hour Flag",
        H."Hour Sort",
        H."Time Key",
        zefname,
        zelname,
        zpcd_xrf,
        NULL AS meal_hours_to_ignore
    FROM
        {{ ref('hour') }} H
        FULL OUTER JOIN {{ ref('t_dayforce') }} D
        ON H."24 Hour" BETWEEN LEFT(
            zpch_tst,
            2
        )
        AND LEFT(
            CASE
                WHEN zpch_ted = '000000' THEN '236000'
                ELSE zpch_ted
            END,
            2
        )
        JOIN latest_punch_record p
        ON d.calday = p.calday
        AND d.rt_salesno = p.rt_salesno
        AND d.zpch_sft = p.zpch_sft
        AND p.latest_ztrn_time = d.ztrn_time
        AND p.unique_record_id = CASE
            WHEN d.zpch_sft = 'SHIFT' THEN COALESCE(
                ZSCH_HSH,
                ZPCH_HSH
            )
            WHEN d.zpch_sft IN (
                'MEAL',
                'BREAK'
            ) THEN COALESCE(
                ZSCH_MHSH,
                ZPCH_HSH
            )
            WHEN D.ZPCH_SFT = 'TRANSFER' THEN ZPCH_HSH
        END
    GROUP BY ALL
    
    UNION ALL
    
    SELECT
        "Operating Hour",
        calday,
        plant,
        rt_salesno,
        NULL AS "Shift/Meal",
        NULL AS "Punch Start Date",
        NULL AS "Punch Start Time",
        NULL AS "Punch Start Hour",
        NULL AS "Punch Start Minute",
        NULL AS "Punch End Date",
        NULL AS "Punch End Time",
        NULL AS "Punch End Hour",
        NULL AS "Punch End Minute",
        NULL AS "Hour Flag",
        "Hour Sort",
        "Time Key",
        zefname,
        zelname,
        NULL AS zpcd_xrf,
        meal_hours_to_ignore
    FROM
        meal_hours_to_exclude
)
SELECT
    "Operating Hour",
    calday,
    l.location_key AS "Location Key",
    rt_salesno,
    "Time Key",
    SUM(
        CASE
            WHEN "Shift/Meal" = 'SHIFT'
            AND COALESCE(
                zpcd_xrf,
                ''
            ) = '' THEN "Hour Flag"
            ELSE 0
        END
    ) gross_shift,
    SUM(
        CASE
            WHEN "Shift/Meal" = 'MEAL'
            AND COALESCE(
                zpcd_xrf,
                ''
            ) = '' THEN "Hour Flag"
            ELSE 0
        END
    ) AS meal_hrs,
    SUM(
        CASE
            WHEN "Shift/Meal" = 'TRANSFER'
            AND COALESCE(
                zpcd_xrf,
                ''
            ) = 'NONPROD' THEN "Hour Flag"
            ELSE 0
        END
    ) AS transfer_hrs,
    SUM(meal_hours_to_ignore) AS meal_hrs_to_add_back
FROM
    munged_labor_hours A
    LEFT JOIN {{ ref('dim_location') }} l
    ON A.plant = l.store_num
    AND l.distr_chnl_id IN (
        'R3',
        'F4',
        'R6'
    )
WHERE
    calday >= '20230129'
GROUP BY ALL

CREATE OR REPLACE PROCEDURE "USP_POPULATE_MADEWELL_MARKETING_LOYALTY"()
RETURNS VARCHAR(100)
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE
    StartDate INTEGER;
    EndDate INTEGER;

BEGIN

StartDate := (
        SELECT
            MAX(ID)
        FROM
            ANALYTICS.TIMESUMMARY
        WHERE
            FISCALYEAR = (
                SELECT
                    FISCALYEAR
                FROM
                    CDP.PUBLIC.TIMESUMMARY
                WHERE
                    TO_DATE(DATEINUNIX) > CURRENT_DATE - 7
                    AND TO_DATE(DATEINUNIX) <= CURRENT_DATE
                    AND FISCALDAYOFWEEK = 7
            ) - 2
            AND FISCALDAYOFMONTH = 1
            AND FISCALMONTH = 1
    );

    EndDate := (
        SELECT
            MAX(ID)
        FROM
            CDP.PUBLIC.TIMESUMMARY TS
        WHERE
            TS.DATEINUNIX::DATE <= CURRENT_DATE::DATE
            AND TS.FISCALDAYOFWEEK = 7
    );

CREATE OR REPLACE TEMPORARY TABLE TEMP.LOYALTY_TIER_MONTH_MW
AS
WITH MONTH AS
(
    SELECT
    FISCALYEAR,
    FISCALMONTH,
    MAX(FISCALWEEK) AS WEEK
    FROM
    CDP.PUBLIC.TIMESUMMARY
    WHERE ID >= :StartDate
    AND ID <= :EndDate
    GROUP BY ALL
)
SELECT
    MASTERCUSTOMERID,
    FISCALYEAR,
    COALESCE("2", 5) AS "March Loyalty Tier Year Status",
    COALESCE("4", 5) AS "May Loyalty Tier Year Status",
    COALESCE("5", 5) AS "June Loyalty Tier Year Status",
    COALESCE("6", 5) AS "July Loyalty Tier Year Status",
    COALESCE("7", 5) AS "August Loyalty Tier Year Status",
    COALESCE("8", 5) AS "September Loyalty Tier Year Status",
    COALESCE("9", 5) AS "October Loyalty Tier Year Status",
    COALESCE("10", 5) AS "November Loyalty Tier Year Status",
    COALESCE("11", 5) AS "December Loyalty Tier Year Status"
FROM (
    SELECT
        CS.MASTERCUSTOMERID,
        CS.FISCALYEAR,
        CS.FISCALMONTH,
        CASE CS.LOYALTY_TIER 
            WHEN ''Insider'' THEN 1
            WHEN ''Star'' THEN 2
            WHEN ''Icon'' THEN 3
            WHEN ''Icon+'' THEN 4
        END AS LOYALTY_TIER
    FROM RPT.MASTERCUSTOMER_SNAPSHOT_TIER CS
    WHERE EXISTS (
        SELECT 1
        FROM "MONTH" TS
        WHERE TS."WEEK" = CS.FISCALWEEK
          AND TS.FISCALYEAR = CS.FISCALYEAR
    )
)
PIVOT (
    MAX(LOYALTY_TIER)
    FOR FISCALMONTH IN (2,4,5,6,7,8,9,10,11)
);

CREATE OR REPLACE TEMPORARY TABLE TEMP.LOYALTY_TIER_FM_FEB_MW
AS
(
    SELECT
    DISTINCT
    FISCALYEAR,
    "MasterCustomer ID" AS MASTERCUSTOMERID,
    CASE "Loyalty Tier Year" 
        WHEN ''Insider'' THEN 1
        WHEN ''Star'' THEN 2
        WHEN ''Icon'' THEN 3
        WHEN ''Icon+'' THEN 4
    END AS "Jan Loyalty Tier Year Status"
    FROM
    RPT."MADEWELL LOYALTY TIER" LT
    JOIN CDP.PUBLIC.TIMESUMMARY TS ON LT."Date Key" = TS.ID
);


CREATE OR REPLACE TEMPORARY TABLE TEMP.LOYALTY_TIER_BY_MONTH_MW
AS
WITH MONTH AS
(
    SELECT
    FISCALYEAR,
    FISCALMONTH,
    MAX(FISCALWEEK) AS WEEK
    FROM
    CDP.PUBLIC.TIMESUMMARY
    WHERE ID >= :StartDate
    AND ID <= :EndDate
    GROUP BY ALL
)
SELECT
    CS.MASTERCUSTOMERID,
    CS.FISCALYEAR,
    CS.FISCALMONTH,
    CASE CS.LOYALTY_TIER 
        WHEN ''Insider'' THEN 1
        WHEN ''Star'' THEN 2
        WHEN ''Icon'' THEN 3
        WHEN ''Icon+'' THEN 4
    END AS "Feb Loyalty Tier Year Status"
FROM RPT.MASTERCUSTOMER_SNAPSHOT_TIER CS
WHERE EXISTS (
    SELECT 1
    FROM "MONTH" TS
    WHERE TS."WEEK" = CS.FISCALWEEK
      AND TS.FISCALYEAR = CS.FISCALYEAR
);


CREATE OR REPLACE TEMPORARY TABLE TEMP.LOYALTY_TIER_BY_QUARTER_MW
AS
WITH MONTH AS
(
    SELECT
    FISCALYEAR,
    FISCALQUARTER,
    MAX(FISCALWEEK) AS WEEK
    FROM
    CDP.PUBLIC.TIMESUMMARY
    WHERE ID >= :StartDate
    AND ID <= :EndDate
    GROUP BY ALL
)
SELECT
    CS.MASTERCUSTOMERID,
    CS.FISCALYEAR,
    CS.FISCALQUARTER,
    CASE CS.LOYALTY_TIER 
        WHEN ''Insider'' THEN 1
        WHEN ''Star'' THEN 2
        WHEN ''Icon'' THEN 3
        WHEN ''Icon+'' THEN 4
    END AS "April Loyalty Tier Year Status"
FROM RPT.MASTERCUSTOMER_SNAPSHOT_TIER CS
WHERE EXISTS (
    SELECT 1
    FROM "MONTH" TS
    WHERE TS."WEEK" = CS.FISCALWEEK
      AND TS.FISCALYEAR = CS.FISCALYEAR
);



CREATE OR REPLACE TEMPORARY TABLE TEMP.LOYALTY_TIER_MONTH_PW_MW
AS
WITH MONTH_PW AS
(
    SELECT
    FISCALYEAR,
    FISCALMONTH,
    CASE WHEN MAX(FISCALWEEK) - 1 = 0 THEN 1 ELSE MAX(FISCALWEEK) - 1 END AS WEEK
    FROM
    CDP.PUBLIC.TIMESUMMARY
    WHERE ID >= :StartDate
    AND ID <= :EndDate
    GROUP BY ALL
)
SELECT
    MASTERCUSTOMERID,
    FISCALYEAR,
    COALESCE("1", 5) AS "Feb Prev Loyalty Tier Year Status",
    COALESCE("2", 5) AS "March Prev Loyalty Tier Year Status",
    COALESCE("3", 5) AS "April Prev Loyalty Tier Year Status",
    COALESCE("4", 5) AS "May Prev Loyalty Tier Year Status",
    COALESCE("5", 5) AS "June Prev Loyalty Tier Year Status",
    COALESCE("6", 5) AS "July Prev Loyalty Tier Year Status",
    COALESCE("7", 5) AS "August Prev Loyalty Tier Year Status",
    COALESCE("8", 5) AS "September Prev Loyalty Tier Year Status",
    COALESCE("9", 5) AS "October Prev Loyalty Tier Year Status",
    COALESCE("10", 5) AS "November Prev Loyalty Tier Year Status",
    COALESCE("11", 5) AS "December Prev Loyalty Tier Year Status",
    COALESCE("12", 5) AS "Jan Prev Loyalty Tier Year Status",
FROM (
    SELECT
        CS.MASTERCUSTOMERID,
        CS.FISCALYEAR,
        CS.FISCALMONTH,
        CASE CS.LOYALTY_TIER 
            WHEN ''Insider'' THEN 1
            WHEN ''Star'' THEN 2
            WHEN ''Icon'' THEN 3
            WHEN ''Icon+'' THEN 4
        END AS LOYALTY_TIER
    FROM RPT.MASTERCUSTOMER_SNAPSHOT_TIER CS
    WHERE EXISTS (
        SELECT 1
        FROM MONTH_PW TS
        WHERE TS."WEEK" = CS.FISCALWEEK
          AND TS.FISCALYEAR = CS.FISCALYEAR
    )
)
PIVOT (
    MAX(LOYALTY_TIER)
    FOR FISCALMONTH IN (1,2,3,4,5,6,7,8,9,10,11,12)
);


CREATE OR REPLACE TEMPORARY TABLE TEMP.LOYALTY_TIER_CURR_MONTH_LY_MW
AS
WITH MONTH_LY AS
(
    SELECT
    FISCALYEAR - 1 AS FISCALYEAR,
    MAX(FISCALWEEK) AS WEEK
    FROM
    CDP.PUBLIC.TIMESUMMARY
    WHERE ID = (
        SELECT
        MAX(ID)
        FROM
        CDP.PUBLIC.TIMESUMMARY
        WHERE DATEINUNIX::DATE > CURRENT_DATE() - 7
        AND DATEINUNIX::DATE <= CURRENT_DATE()
        AND FISCALDAYOFWEEK = 7
        
    )
    GROUP BY ALL
)
SELECT
    CS.MASTERCUSTOMERID,
    CS.FISCALYEAR,
    CASE CS.LOYALTY_TIER 
      WHEN ''Insider'' THEN 1
      WHEN ''Star'' THEN 2
      WHEN ''Icon'' THEN 3
      WHEN ''Icon+'' THEN 4
    END AS "Curr Loyalty Tier Year Status"
FROM RPT.MASTERCUSTOMER_SNAPSHOT_TIER CS
WHERE EXISTS (
    SELECT 1
    FROM MONTH_LY TS
    WHERE TS."WEEK" = CS.FISCALWEEK
      AND TS.FISCALYEAR = CS.FISCALYEAR
);


CREATE OR REPLACE TEMPORARY TABLE TEMP.LOYALTY_TIER_CURR_MONTH_PW_LY_MW
AS
WITH CURRENT_WEEK AS(
    SELECT MAX(FISCALYEAR) - 1 AS FISCALYEAR, MAX(FISCALWEEK) - 1 AS FISCALWEEK FROM CDP.PUBLIC.TIMESUMMARY
    WHERE DATEINUNIX::DATE <= CURRENT_DATE AND DATEINUNIX::DATE >= CURRENT_DATE - 7 AND FISCALDAYOFWEEK = 7
),
FINAL_SELECTION AS (
    SELECT CASE WHEN FISCALWEEK = 0 THEN FISCALYEAR - 1 ELSE FISCALYEAR END AS FISCALYEAR,
    CASE WHEN FISCALWEEK = 0 THEN (SELECT MAX(FISCALWEEK) FROM CDP.PUBLIC.TIMESUMMARY WHERE FISCALYEAR = (SELECT FISCALYEAR - 1 FROM CURRENT_WEEK)) ELSE FISCALWEEK END AS WEEK
    FROM CURRENT_WEEK
)
SELECT
    CS.MASTERCUSTOMERID,
    CS.FISCALYEAR,
    CASE CS.LOYALTY_TIER 
        WHEN ''Insider'' THEN 1
        WHEN ''Star'' THEN 2
        WHEN ''Icon'' THEN 3
        WHEN ''Icon+'' THEN 4
    END AS "Curr Loyalty Tier Year Status"
FROM RPT.MASTERCUSTOMER_SNAPSHOT_TIER CS
WHERE EXISTS (
    SELECT 1
    FROM FINAL_SELECTION TS
    WHERE TS."WEEK" = CS.FISCALWEEK
      AND TS.FISCALYEAR = CS.FISCALYEAR
);


CREATE OR REPLACE TEMPORARY TABLE TEMP.FACT_GET_TIER_YEAR_WEEK_MW AS
SELECT DISTINCT FISCALYEAR, FISCALWEEK, "MasterCustomer ID" as MASTERCUSTOMERID, 
    CASE "Loyalty Tier"
      WHEN ''Insider'' THEN 1
      WHEN ''Star'' THEN 2
      WHEN ''Icon'' THEN 3
      WHEN ''Icon+'' THEN 4
      ELSE 5
    END AS "Loyalty Tier Week Status"
    FROM RPT."MADEWELL LOYALTY TIER" LT
    JOIN CDP.PUBLIC.TIMESUMMARY TS ON LT."Date Key" = TS.ID;

CREATE OR REPLACE TABLE Temp."MADEWELL MARKETING LOYALTY"(
    "Loyalty Key" NUMBER(38, 0),
    "Loyalty Tier Week Status" INT,
    "Feb Loyalty Tier Year Status" INT,
    "March Loyalty Tier Year Status" INT,
    "April Loyalty Tier Year Status" INT,
    "May Loyalty Tier Year Status" INT,
    "June Loyalty Tier Year Status" INT,
    "July Loyalty Tier Year Status" INT,
    "August Loyalty Tier Year Status" INT,
    "September Loyalty Tier Year Status" INT,
    "October Loyalty Tier Year Status" INT,
    "November Loyalty Tier Year Status" INT,
    "December Loyalty Tier Year Status" INT,
    "Jan Loyalty Tier Year Status" INT,
    "Curr Loyalty Tier Year Status" INT,
    "Feb Prev Loyalty Tier Year Status" INT,
    "March Prev Loyalty Tier Year Status" INT,
    "April Prev Loyalty Tier Year Status" INT,
    "May Prev Loyalty Tier Year Status" INT,
    "June Prev Loyalty Tier Year Status" INT,
    "July Prev Loyalty Tier Year Status" INT,
    "August Prev Loyalty Tier Year Status" INT,
    "September Prev Loyalty Tier Year Status" INT,
    "October Prev Loyalty Tier Year Status" INT,
    "November Prev Loyalty Tier Year Status" INT,
    "December Prev Loyalty Tier Year Status" INT,
    "Jan Prev Loyalty Tier Year Status" INT,
    "Curr Prev Loyalty Tier Year Status" INT,
    "Last Modified Date" TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP() 
);


INSERT INTO Temp."MADEWELL MARKETING LOYALTY"(
    "Loyalty Key",
    "Loyalty Tier Week Status",
    "Feb Loyalty Tier Year Status",
    "March Loyalty Tier Year Status",
    "April Loyalty Tier Year Status",
    "May Loyalty Tier Year Status",
    "June Loyalty Tier Year Status",
    "July Loyalty Tier Year Status",
    "August Loyalty Tier Year Status",
    "September Loyalty Tier Year Status",
    "October Loyalty Tier Year Status",
    "November Loyalty Tier Year Status",
    "December Loyalty Tier Year Status",
    "Jan Loyalty Tier Year Status",
    "Curr Loyalty Tier Year Status",
    "Feb Prev Loyalty Tier Year Status",
    "March Prev Loyalty Tier Year Status",
    "April Prev Loyalty Tier Year Status",
    "May Prev Loyalty Tier Year Status",
    "June Prev Loyalty Tier Year Status",
    "July Prev Loyalty Tier Year Status",
    "August Prev Loyalty Tier Year Status",
    "September Prev Loyalty Tier Year Status",
    "October Prev Loyalty Tier Year Status",
    "November Prev Loyalty Tier Year Status",
    "December Prev Loyalty Tier Year Status",
    "Jan Prev Loyalty Tier Year Status",
    "Curr Prev Loyalty Tier Year Status"
)

SELECT DISTINCT
    T."Loyalty Key",
    COALESCE(LT."Loyalty Tier Week Status", 5) as "Loyalty Tier Week Status",
    COALESCE("Feb Loyalty Tier Year Status", 5) AS "Feb Loyalty Tier Year Status",
    COALESCE("March Loyalty Tier Year Status", 5) AS "March Loyalty Tier Year Status",
    COALESCE("April Loyalty Tier Year Status", 5) AS "April Loyalty Tier Year Status",
    COALESCE("May Loyalty Tier Year Status", 5) AS "May Loyalty Tier Year Status",
    COALESCE("June Loyalty Tier Year Status", 5) AS "June Loyalty Tier Year Status",
    COALESCE("July Loyalty Tier Year Status", 5) AS "July Loyalty Tier Year Status",
    COALESCE("July Loyalty Tier Year Status", 5) AS "August Loyalty Tier Year Status",
    COALESCE("September Loyalty Tier Year Status", 5) AS "September Loyalty Tier Year Status",
    COALESCE("October Loyalty Tier Year Status", 5) AS "October Loyalty Tier Year Status",
    COALESCE("November Loyalty Tier Year Status", 5) AS "November Loyalty Tier Year Status",
    COALESCE("December Loyalty Tier Year Status", 5) AS "December Loyalty Tier Year Status",
    COALESCE("Jan Loyalty Tier Year Status", 5) AS "Jan Loyalty Tier Year Status",
    COALESCE(TM_LY."Curr Loyalty Tier Year Status", 5) AS "Curr Loyalty Tier Year Status",
    COALESCE("Feb Prev Loyalty Tier Year Status", 5) AS "Feb Prev Loyalty Tier Year Status",
    COALESCE("March Prev Loyalty Tier Year Status", 5) AS "March Prev Loyalty Tier Year Status",
    COALESCE("April Prev Loyalty Tier Year Status", 5) AS "April Prev Loyalty Tier Year Status",
    COALESCE("May Prev Loyalty Tier Year Status", 5) AS "May Prev Loyalty Tier Year Status",
    COALESCE("June Prev Loyalty Tier Year Status", 5) AS "June Prev Loyalty Tier Year Status",
    COALESCE("July Prev Loyalty Tier Year Status", 5) AS "July Prev Loyalty Tier Year Status",
    COALESCE("July Prev Loyalty Tier Year Status", 5) AS "August Prev Loyalty Tier Year Status",
    COALESCE("September Prev Loyalty Tier Year Status", 5) AS "September Prev Loyalty Tier Year Status",
    COALESCE("October Prev Loyalty Tier Year Status", 5) AS "October Prev Loyalty Tier Year Status",
    COALESCE("November Prev Loyalty Tier Year Status", 5) AS "November Prev Loyalty Tier Year Status",
    COALESCE("December Prev Loyalty Tier Year Status", 5) AS "December Prev Loyalty Tier Year Status",
    COALESCE("Jan Prev Loyalty Tier Year Status", 5) AS "Jan Prev Loyalty Tier Year Status",
    COALESCE(TPW_LY."Curr Loyalty Tier Year Status", 5) AS "Curr Prev Loyalty Tier Year Status"
FROM RPT."MADEWELL MARKETING" T
JOIN CDP.PUBLIC.TIMESUMMARY TS
    ON T."Transaction Date Id" = TS.ID
JOIN RPT."MADEWELL CUSTOMER" TT
    ON T."MasterCustomerId" = TT."Customer Id"
LEFT JOIN TEMP.FACT_GET_TIER_YEAR_WEEK_MW LT
    ON TS.FISCALYEAR = LT.FISCALYEAR
   AND TS.FISCALWEEK = LT.FISCALWEEK
   AND TT.MASTERCUSTOMERID = LT.MASTERCUSTOMERID
LEFT JOIN TEMP.LOYALTY_TIER_BY_MONTH_MW BM 
    ON TS.FISCALYEAR = BM.FISCALYEAR
   AND TS.FISCALMONTH = BM.FISCALMONTH
   AND TT.MASTERCUSTOMERID = BM.MASTERCUSTOMERID
LEFT JOIN TEMP.LOYALTY_TIER_BY_QUARTER_MW BQ
    ON TS.FISCALYEAR = BQ.FISCALYEAR
   AND TS.FISCALQUARTER = BQ.FISCALQUARTER
   AND TT.MASTERCUSTOMERID = BQ.MASTERCUSTOMERID 
LEFT JOIN TEMP.LOYALTY_TIER_MONTH_MW TM
    ON TS.FISCALYEAR = TM.FISCALYEAR
   AND TT.MASTERCUSTOMERID = TM.MASTERCUSTOMERID
LEFT JOIN TEMP.LOYALTY_TIER_MONTH_PW_MW TPW
    ON TS.FISCALYEAR = TPW.FISCALYEAR
   AND TT.MASTERCUSTOMERID = TPW.MASTERCUSTOMERID
LEFT JOIN TEMP.LOYALTY_TIER_CURR_MONTH_LY_MW AS TM_LY
    ON TS.FISCALYEAR = TM_LY.FISCALYEAR
   AND TT.MASTERCUSTOMERID = TM_LY.MASTERCUSTOMERID
LEFT JOIN TEMP.LOYALTY_TIER_CURR_MONTH_PW_LY_MW TPW_LY
    ON TS.FISCALYEAR = TPW_LY.FISCALYEAR
   AND TT.MASTERCUSTOMERID = TPW_LY.MASTERCUSTOMERID
LEFT JOIN TEMP.LOYALTY_TIER_FM_FEB_MW FEB_TM
    ON TS.FISCALYEAR = FEB_TM.FISCALYEAR
   AND TT.MASTERCUSTOMERID = FEB_TM.MASTERCUSTOMERID;

DROP TABLE IF EXISTS TEMP.FACT_GET_TIER_YEAR_WEEK_MW;
DROP TABLE IF EXISTS TEMP.LOYALTY_TIER_MONTH_MW;
DROP TABLE IF EXISTS TEMP.LOYALTY_TIER_BY_MONTH_MW;
DROP TABLE IF EXISTS TEMP.LOYALTY_TIER_BY_QUARTER_MW;
DROP TABLE IF EXISTS TEMP.LOYALTY_TIER_MONTH_PW_MW;
DROP TABLE IF EXISTS TEMP.LOYALTY_TIER_CURR_MONTH_LY_MW;
DROP TABLE IF EXISTS TEMP.LOYALTY_TIER_CURR_MONTH_PW_LY_MW;


DROP TABLE IF EXISTS RPT."MADEWELL MARKETING LOYALTY";
ALTER TABLE Temp."MADEWELL MARKETING LOYALTY" RENAME TO RPT."MADEWELL MARKETING LOYALTY";

RETURN ''Table RPT."MADEWELL MARKETING LOYALTY" created or replaced successfully.'';

END;
';

CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_CUSTOMER_SNAPSHOT_LOYALTY_TIER_ADHOC()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN

    CREATE OR REPLACE TABLE RPT."Customer - Snapshot_Loyalty_Tier" AS
    WITH CTE AS (
        SELECT DISTINCT
            "Loyalty Tier" AS "Loyalty Tier Week",
            CASE "Loyalty Tier"
                WHEN ''Green'' THEN 6
                WHEN ''Navy'' THEN 7
                WHEN ''Gold'' THEN 8
                ELSE 9
            END AS "Loyalty Tier Week Num",
            "Loyalty Tier Month",
            CASE "Loyalty Tier Month"
                WHEN ''Green'' THEN 6
                WHEN ''Navy'' THEN 7
                WHEN ''Gold'' THEN 8
                ELSE 9
            END AS "Loyalty Tier Month Num",
            "Loyalty Tier Quarter",
            CASE "Loyalty Tier Quarter"
                WHEN ''Green'' THEN 6
                WHEN ''Navy'' THEN 7
                WHEN ''Gold'' THEN 8
                ELSE 9
            END AS "Loyalty Tier Quarter Num",
            "Loyalty Tier Year",
            CASE "Loyalty Tier Year"
                WHEN ''Green'' THEN 6
                WHEN ''Navy'' THEN 7
                WHEN ''Gold'' THEN 8
                ELSE 9
            END AS "Loyalty Tier Year Num",
            "Loyalty Tier Year LY" AS "Loyalty Tier LY Same",
            CASE "Loyalty Tier Year LY"
                WHEN ''Green'' THEN 6
                WHEN ''Navy'' THEN 7
                WHEN ''Gold'' THEN 8
                ELSE 9
            END AS "Loyalty Tier LY Same Num",
            CASE "LW Loyalty Tier"
                WHEN ''Green'' THEN 6
                WHEN ''Navy'' THEN 7
                WHEN ''Gold'' THEN 8
                ELSE 9
            END AS "LW Loyalty Tier Num"
        FROM EDW_MARKETING_PRD.RPT."PASSPORT LOYALTY TIER"
    ),
    CTE_MW AS (
        SELECT DISTINCT
            CSU."Loyalty Tier" AS "Loyalty Tier Week",
            CSU."Loyalty Tier Month",
            CSU."Loyalty Tier Quarter",
            CSU."Loyalty Tier Year",
            CSU."Loyalty Tier Year LY" AS "Loyalty Tier LY Same",
            CASE CSU."Loyalty Tier"
                WHEN ''Insider'' THEN 1
                WHEN ''Star'' THEN 2
                WHEN ''Icon'' THEN 3
                WHEN ''Icon+'' THEN 4
                ELSE 5
            END AS "Loyalty Tier Week Num",
            CASE CSU."Loyalty Tier Month"
                WHEN ''Insider'' THEN 1
                WHEN ''Star'' THEN 2
                WHEN ''Icon'' THEN 3
                WHEN ''Icon+'' THEN 4
                ELSE 5
            END AS "Loyalty Tier Month Num",
            CASE CSU."Loyalty Tier Quarter"
                WHEN ''Insider'' THEN 1
                WHEN ''Star'' THEN 2
                WHEN ''Icon'' THEN 3
                WHEN ''Icon+'' THEN 4
                ELSE 5
            END AS "Loyalty Tier Quarter Num",
            CASE CSU."Loyalty Tier Year"
                WHEN ''Insider'' THEN 1
                WHEN ''Star'' THEN 2
                WHEN ''Icon'' THEN 3
                WHEN ''Icon+'' THEN 4
                ELSE 5
            END AS "Loyalty Tier Year Num",
            CASE CSU."Loyalty Tier Year LY"
                WHEN ''Insider'' THEN 1
                WHEN ''Star'' THEN 2
                WHEN ''Icon'' THEN 3
                WHEN ''Icon+'' THEN 4
                ELSE 5
            END AS "Loyalty Tier LY Same Num",
            CASE CSU."LW Loyalty Tier"
                WHEN ''Insider'' THEN 1
                WHEN ''Star'' THEN 2
                WHEN ''Icon'' THEN 3
                WHEN ''Icon+'' THEN 4
                ELSE 5
            END AS "LW Loyalty Tier Num"
        FROM EDW_MARKETING_PRD.RPT."MADEWELL LOYALTY TIER" CSU
    )
    SELECT DISTINCT
        ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR("Loyalty Tier Week Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("Loyalty Tier Month Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("Loyalty Tier Quarter Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("Loyalty Tier Year Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("Loyalty Tier LY Same Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("LW Loyalty Tier Num"), '''') || ''|''
        ))) AS "Hash Key - Loyalty Tier",
        "Loyalty Tier Week Num" AS "Loyalty Tier Week",
        "Loyalty Tier Month Num" AS "Loyalty Tier Month",
        "Loyalty Tier Quarter Num" AS "Loyalty Tier Quarter",
        "Loyalty Tier Year Num" AS "Loyalty Tier Year",
        "Loyalty Tier LY Same Num" AS "Loyalty Tier LY Same",
        "LW Loyalty Sub Tier",
        CASE WHEN "LW Loyalty Sub Tier" = ''Non-Loyalty'' THEN ''Non-Loyalty''
            ELSE ''Loyalty'' END AS "LW Loyalty/Non-Loyalty",
        case "LW Loyalty Tier"
            when ''Green'' then 1
            when ''Navy'' then 2
            when ''Gold'' then 3
            when ''Non-Loyalty'' then 8
            else 5
        end as "LW Loyalty Tier Sort",
    FROM CTE

    UNION

    SELECT DISTINCT
        ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR("Loyalty Tier Week Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("Loyalty Tier Month Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("Loyalty Tier Quarter Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("Loyalty Tier Year Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("Loyalty Tier LY Same Num"), '''') || ''|'' ||
            IFNULL(TO_VARCHAR("LW Loyalty Tier Num"), '''') || ''|''
        ))) AS "Hash Key - Loyalty Tier",
        "Loyalty Tier Week Num" AS "Loyalty Tier Week",
        "Loyalty Tier Month Num" AS "Loyalty Tier Month",
        "Loyalty Tier Quarter Num" AS "Loyalty Tier Quarter",
        "Loyalty Tier Year Num" AS "Loyalty Tier Year",
        "Loyalty Tier LY Same Num" AS "Loyalty Tier LY Same",
        "LW Loyalty Sub Tier",
        CASE WHEN "LW Loyalty Sub Tier" = ''Non-Loyalty'' THEN ''Non-Loyalty''
            ELSE ''Loyalty'' END AS "LW Loyalty/Non-Loyalty",
        case "LW Loyalty Tier"
            when ''Insider'' then 4
            when ''Star'' then 5
            when ''Icon'' then 6
            when ''Icon+'' then 7
            when ''Non-Loyalty'' then 8
            else 5
        end as "LW Loyalty Tier Sort"
    FROM CTE_MW;

    RETURN ''Table RPT."Customer - Snapshot Loyalty Tier" created successfully.'';
END;
';
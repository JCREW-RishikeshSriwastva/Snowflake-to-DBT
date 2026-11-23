CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_TRANSACTION_LOYALTY_ADHOC()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN

    CREATE OR REPLACE TABLE RPT."Transaction - Loyalty Adhoc" AS

    -- MW side
    SELECT DISTINCT
        (CASE WHEN TS.c_loyaltyFlag IS NOT NULL THEN ''Yes'' ELSE ''No'' END) AS "Loyalty Flag (Yes/No)",
        (CASE WHEN TS.c_loyaltyPointsRedeemedFlag = ''Y'' THEN ''Yes'' ELSE ''No'' END) AS "Loyalty Points Redeemed Flag (Yes/No)",
        CASE
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%INSIDER%'' THEN ''Insider''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%STAR%''    THEN ''Star''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%ICON+%''   THEN ''Icon''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%ICON%''    THEN ''Icon''
            ELSE ''Non-Loyalty''
        END AS "Loyalty Sub Tier",
        CASE
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%INSIDER%'' THEN ''Insider''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%STAR%''    THEN ''Star''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%ICON+%''   THEN ''Icon+''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%ICON%''    THEN ''Icon''
            ELSE ''Non-Loyalty''
        END AS "Loyalty Tier",
        CASE "Loyalty Tier"
            WHEN ''Insider''     THEN 1
            WHEN ''Star''        THEN 2
            WHEN ''Icon''        THEN 3
            WHEN ''Icon+''       THEN 4
            WHEN ''Non-Loyalty'' THEN 5
        END AS "Loyalty Tier Sort",
        CASE "Loyalty Tier"
            WHEN ''Insider''     THEN ''Loyalty''
            WHEN ''Star''        THEN ''Loyalty''
            WHEN ''Icon''        THEN ''Loyalty''
            WHEN ''Icon+''       THEN ''Loyalty''
            WHEN ''Non-Loyalty'' THEN ''Non-Loyalty''
        END AS "Loyalty/Non-Loyalty",
        CASE "Loyalty Sub Tier"
            WHEN ''Insider''     THEN 1
            WHEN ''Star''        THEN 2
            WHEN ''Icon''        THEN 3
            WHEN ''Non-Loyalty'' THEN 5
        END AS "Loyalty Sub Tier Sort",
        LOWER(TRIM(C_OFFERSPOSCODES))  AS "Offer Pos Codes",
        C_OFFERSREDEEMED               AS "Offers Redeemed",
        (CASE WHEN TS.c_offersRedeemedFlag = ''Y'' THEN ''Yes'' ELSE ''No'' END)  AS "Offer Redeemed Flag (Yes/No)",
        C_REWARDSCODES                 AS "Reward Codes",
        C_REWARDSREDEEMED              AS "Rewards Redeemed",
        (CASE WHEN TS.c_rewardsRedeemedFlag = ''Y'' THEN ''Yes'' ELSE ''No'' END) AS "Rewards Redeemed Flag (Yes/No)",
        ABS(TO_NUMBER(HASH(IFNULL(TO_VARCHAR(C_LOYALTYFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(C_LOYALTYPOINTSREDEEMEDFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(C_LOYALTYTIER), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSPOSCODES), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSREDEEMED), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSREDEEMEDFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSCODES), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSREDEEMED), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSREDEEMEDFLAG), '''') || ''MW''))) AS HASHKEY_LOYALTY,
        CASE
            WHEN C_LOYALTYTIER IN (''INSIDER'', ''STAR'', ''ICON'', ''ICON+'') THEN ''Yes''
            ELSE ''No''
        END AS "Transaction Loyalty Flag (Yes/No)",

        CASE WHEN TS.c_offersRedeemedFlag = ''Y'' THEN 1 ELSE 2 END AS "Offer Redeemed Flag (Yes/No) Sort",
        CASE WHEN TS.c_rewardsRedeemedFlag = ''Y'' THEN 1 ELSE 2 END AS "Rewards Redeemed Flag (Yes/No) Sort",
        CASE
            WHEN C_LOYALTYTIER IN (''INSIDER'', ''STAR'', ''ICON'', ''ICON+'') THEN 1
            ELSE 2
        END AS "Transaction Loyalty Flag (Yes/No) Sort"
    FROM CDP.PUBLIC.TransactionSummary TS
    WHERE YEAR(TransactionDate) >= 2021

    UNION

    -- JCFA side
    SELECT DISTINCT
        (CASE WHEN c_loyaltyFlag IS NOT NULL THEN ''Yes'' ELSE ''No'' END) AS "Loyalty Flag (Yes/No)",
        (CASE WHEN c_loyaltyPointsRedeemedFlag = ''Y'' THEN ''Yes'' ELSE ''No'' END) AS "Loyalty Points Redeemed Flag (Yes/No)",
        CASE
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%GREEN%'' THEN ''Green''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%NAVY%''  THEN ''Navy''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%GOLD%''  THEN ''Gold''
            ELSE ''Non-Loyalty''
        END AS "Loyalty Sub Tier",
        CASE
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%GREEN%'' THEN ''Green''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%NAVY%''  THEN ''Navy''
            WHEN UPPER(C_LOYALTYTIER) LIKE ''%GOLD%''  THEN ''Gold''
            ELSE ''Non-Loyalty''
        END AS "Loyalty Tier",
        CASE "Loyalty Tier"
            WHEN ''Green''       THEN 6
            WHEN ''Navy''        THEN 7
            WHEN ''Gold''        THEN 8
            WHEN ''Non-Loyalty'' THEN 5
        END AS "Loyalty Tier Sort",
        CASE "Loyalty Tier"
            WHEN ''Green''       THEN ''Loyalty''
            WHEN ''Navy''        THEN ''Loyalty''
            WHEN ''Gold''        THEN ''Loyalty''
            WHEN ''Non-Loyalty'' THEN ''Non-Loyalty''
        END AS "Loyalty/Non-Loyalty",
        CASE "Loyalty Sub Tier"
            WHEN ''Green''       THEN 6
            WHEN ''Navy''        THEN 7
            WHEN ''Gold''        THEN 8
            WHEN ''Non-Loyalty'' THEN 5
        END AS "Loyalty Sub Tier Sort",
        LOWER(TRIM(C_OFFERSPOSCODES))  AS "Offer Pos Codes",
        C_OFFERSREDEEMED               AS "Offers Redeemed",
        (CASE WHEN C_TRANSACTIONSUMMARY.c_offersRedeemedFlag = ''Y'' THEN ''Yes'' ELSE ''No'' END)  AS "Offer Redeemed Flag (Yes/No)",
        C_REWARDSCODES                 AS "Reward Codes",
        C_REWARDSREDEEMED              AS "Rewards Redeemed",
        (CASE WHEN C_TRANSACTIONSUMMARY.c_rewardsRedeemedFlag = ''Y'' THEN ''Yes'' ELSE ''No'' END) AS "Rewards Redeemed Flag (Yes/No)",
        ABS(
                TO_NUMBER(
                    HASH(
                        IFNULL(TO_VARCHAR(C_LOYALTYFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(C_LOYALTYPOINTSREDEEMEDFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(C_LOYALTYTIER), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSPOSCODES), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSREDEEMED), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSREDEEMEDFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSCODES), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSREDEEMED), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSREDEEMEDFLAG), '''') || ''|''
                    )
                )
            ) AS HASHKEY_LOYALTY,
        CASE
            WHEN C_LOYALTYTIER IN (''GREEN'', ''NAVY'', ''GOLD'') THEN ''Yes''
            ELSE ''No''
        END AS "Transaction Loyalty Flag (Yes/No)",

        CASE WHEN C_TRANSACTIONSUMMARY.c_offersRedeemedFlag = ''Y'' THEN 1 ELSE 2 END AS "Offer Redeemed Flag (Yes/No) Sort",
        CASE WHEN C_TRANSACTIONSUMMARY.c_rewardsRedeemedFlag = ''Y'' THEN 1 ELSE 2 END AS "Rewards Redeemed Flag (Yes/No) Sort",
        CASE
            WHEN C_LOYALTYTIER IN (''GREEN'', ''NAVY'', ''GOLD'') THEN 1
            ELSE 2
        END AS "Transaction Loyalty Flag (Yes/No) Sort"
    FROM CDP_JC.PUBLIC.TransactionSummary C_TRANSACTIONSUMMARY
    LEFT JOIN CDP_JC.PUBLIC.TIMESUMMARY TS
        ON TO_DATE(TS.DATEINUNIX) = TO_DATE(C_TRANSACTIONSUMMARY.TRANSACTIONTIMESTAMP)
    WHERE FISCALYEAR >= 2021;

    RETURN ''Table RPT."Transaction - Loyalty Adhoc" created successfully.'';
END;
';
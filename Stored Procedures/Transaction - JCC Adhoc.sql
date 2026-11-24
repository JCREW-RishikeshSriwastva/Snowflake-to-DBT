CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_TRANSACTION_JCC_ADHOC()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN

    CREATE OR REPLACE TABLE RPT."Transaction - JCC Adhoc" AS

    -- MW side (no JCCC columns)
    SELECT DISTINCT
        ABS(TO_NUMBER(HASH(
            '''' || ''|'' || '''' || ''|''
        ))) AS "HASHKEY_JCC",
        NULL AS "CoBrand Flag",
        NULL AS "PLCC Code",
        ''No'' AS "JCCC Flag",
        ''None'' AS "JCCC Card Type",
        4 as "JCCC Card Type Sort",
        2 as "JCCC Flag Sort"

    UNION

    -- JCFA side
    SELECT DISTINCT
        ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR(C_COBRANDFLAG), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_PLCCFLAG), '''') || ''|''
        ))) AS "HASHKEY_JCC",
        C_COBRANDFLAG AS "CoBrand Flag",
        C_PLCCFLAG AS "PLCC Code",
        CASE
            WHEN C_PLCCFLAG IN (1, 3) OR C_COBRANDFLAG = 1 THEN ''Yes''
            ELSE ''No''
        END AS "JCCC Flag",
        CASE
            WHEN C_PLCCFLAG IN (1, 3) AND C_COBRANDFLAG = 1 THEN ''PLCC & Co-brand''
            WHEN C_PLCCFLAG IN (1, 3) THEN ''PLCC''
            WHEN C_COBRANDFLAG = 1 THEN ''Co-brand''
            ELSE ''None''
        END AS "JCCC Card Type",
        CASE
            WHEN C_PLCCFLAG IN (1, 3) AND C_COBRANDFLAG = 1 THEN 3
            WHEN C_PLCCFLAG IN (1, 3) THEN 1
            WHEN C_COBRANDFLAG = 1 THEN 2
            ELSE 4
        END AS "JCCC Card Type Sort",
        case "JCCC Flag" when ''Yes'' then 1 when ''No'' then 2 end as "JCCC Flag Sort"
    FROM CDP_JC.PUBLIC.TransactionSummary C_TRANSACTIONSUMMARY
    LEFT JOIN CDP_JC.PUBLIC.TIMESUMMARY TS
        ON TO_DATE(TS.DATEINUNIX) = TO_DATE(C_TRANSACTIONSUMMARY.TRANSACTIONTIMESTAMP)
    WHERE TS.FISCALYEAR >= 2021;

    RETURN ''Table RPT."Transaction - JCC" created successfully.'';
END;
';

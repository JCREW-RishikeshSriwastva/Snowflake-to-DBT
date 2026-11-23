CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_TRANSACTION_JCCC_ADHOC()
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
        ''None'' AS "JCCC Card Type"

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
            WHEN C_PLCCFLAG = ''Y'' OR C_COBRANDFLAG = ''Y'' THEN ''Yes''
            ELSE ''No''
        END AS "JCCC Flag",
        CASE
            WHEN C_PLCCFLAG = ''Y'' AND C_COBRANDFLAG = ''Y'' THEN ''PLCC & Co-brand''
            WHEN C_PLCCFLAG = ''Y'' THEN ''PLCC''
            WHEN C_COBRANDFLAG = ''Y'' THEN ''Co-brand''
            ELSE ''None''
        END AS "JCCC Card Type"
    FROM CDP_JC.PUBLIC.TransactionSummary C_TRANSACTIONSUMMARY
    LEFT JOIN CDP_JC.PUBLIC.TIMESUMMARY TS
        ON TO_DATE(TS.DATEINUNIX) = TO_DATE(C_TRANSACTIONSUMMARY.TRANSACTIONTIMESTAMP)
    WHERE TS.FISCALYEAR >= 2021;

    RETURN ''Table RPT."Transaction - JCC" created successfully.'';
END;
';
CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_TRANSACTION_STATUS_TYPE_FINAL_ADHOC()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN

    CREATE OR REPLACE TABLE RPT."Transaction - Status Type" AS

    -- MW side
    SELECT DISTINCT
        C_STATUSTYPE       AS "Status Type",
        C_STATUSTYPEFM     AS "Status Type - Fiscal Month",
        C_STATUSTYPEFQ     AS "Status Type - Fiscal Quarter",
        C_STATUSTYPEFY     AS "Status Type - Fiscal Year",
        ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR(C_STATUSTYPE),   '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_STATUSTYPEFM), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_STATUSTYPEFQ), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_STATUSTYPEFY), '''') || ''|''
        ))) AS "HASHKEY_StatusType"
    FROM CDP.PUBLIC.TransactionSummary
    WHERE YEAR(TransactionDate) >= 2021

    UNION

    -- JCFA side
    SELECT DISTINCT
        C_STATUSTYPEBRAND     AS "Status Type",
        C_STATUSTYPEBRANDFM   AS "Status Type - Fiscal Month",
        C_STATUSTYPEBRANDFQ   AS "Status Type - Fiscal Quarter",
        C_STATUSTYPEBRANDFY   AS "Status Type - Fiscal Year",
        ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR(C_STATUSTYPEBRAND),   '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_STATUSTYPEBRANDFM), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_STATUSTYPEBRANDFQ), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_STATUSTYPEBRANDFY), '''') || ''|''
        ))) AS "HASHKEY_StatusType"
    FROM CDP_JC.PUBLIC.TransactionSummary
    WHERE YEAR(TransactionDate) >= 2021;

    RETURN ''Table RPT."Transaction - Status Type Final" created successfully.'';
END;
';
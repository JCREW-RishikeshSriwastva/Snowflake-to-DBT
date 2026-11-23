CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_TRANSACTION_ATTRIBUTES_ADHOC()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN

    CREATE OR REPLACE TABLE RPT."Transaction - Attributes  Adhoc" AS

    -- MW side
    SELECT DISTINCT
        ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR(SUBTYPE), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_DIRECTRETURNSTORE), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(C_DEVICETYPE), '''') || ''|''
        ))) AS "HASHKEY_Transaction_Attributes",
        SUBTYPE AS "Transaction Line Sub Type",
        C_DIRECTRETURNSTORE AS "Direct Return Store",
        CASE C_DEVICETYPE 
            WHEN ''APP'' THEN ''App''
            WHEN ''CALL'' THEN ''Call Center'' 
            WHEN ''MBL'' THEN ''Mobile Web''
            WHEN ''RTL'' THEN ''Single Swipe''
            WHEN ''SWP'' THEN ''Single Swipe''
            WHEN ''WEB'' THEN ''Desktop Web''
        ELSE null
        END AS "Device Type"
    FROM CDP.PUBLIC.TransactionSummary TS
    WHERE YEAR(TransactionDate) >= 2021

    UNION

    -- JCFA side
    SELECT DISTINCT
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL(TO_VARCHAR(SUBTYPE), '''') || ''|'' || IFNULL(TO_VARCHAR(C_DIRECTRETURNSTORE), '''') || ''|'' || IFNULL(TO_VARCHAR(C_DEVICETYPE), '''') || ''|''
                )
            )
        )AS "HASHKEY_Transaction_Attributes",
        SUBTYPE AS "Transaction Line Sub Type",
        C_DIRECTRETURNSTORE AS "Direct Return Store",
       CASE C_DEVICETYPE 
            WHEN ''APP'' THEN ''App''
            WHEN ''CALL'' THEN ''Call Center'' 
            WHEN ''MBL'' THEN ''Mobile Web''
            WHEN ''RTL'' THEN ''Single Swipe''
            WHEN ''SWP'' THEN ''Single Swipe''
            WHEN ''WEB'' THEN ''Desktop Web''
        ELSE null
        END AS "Device Type"
    FROM CDP_JC.PUBLIC.TransactionSummary C_TRANSACTIONSUMMARY
    LEFT JOIN CDP_JC.PUBLIC.TIMESUMMARY TS
        ON TO_DATE(TS.DATEINUNIX) = TO_DATE(C_TRANSACTIONSUMMARY.TRANSACTIONTIMESTAMP)
    WHERE TS.FISCALYEAR >= 2021;


    create or replace table rpt."Transaction - Payment Method"
    as
    WITH jcrew_payment_method as
    (
        WITH payment_list AS (
            SELECT
                transactionid,
                LISTAGG(DISTINCT paymentmethodid, '','')
                    WITHIN GROUP (ORDER BY paymentmethodid) AS payment_methods
            FROM cdp_jc.public.transactionpaymentmethodxref
            WHERE DATE(transactiontimestamp) >= DATE(''2024-01-01'')
            GROUP BY transactionid
        )
        SELECT DISTINCT
            t.paymentmethodid,
            p.payment_methods,
            description,
            type
        FROM cdp_jc.public.transactionpaymentmethodxref t
        JOIN payment_list p
            ON t.transactionid = p.transactionid
        LEFT JOIN cdp_jc.public.paymentmethod pm on t.paymentmethodid = pm.id
        WHERE DATE(t.transactiontimestamp) >= DATE(''2024-01-01'')
        ORDER BY 1
    ),
    madewell_payment_method as (
        WITH payment_list AS (
            SELECT
                transactionid,
                LISTAGG(DISTINCT paymentmethodid, '','')
                    WITHIN GROUP (ORDER BY paymentmethodid) AS payment_methods
            FROM cdp.public.transactionpaymentmethodxref
            WHERE DATE(transactiontimestamp) >= DATE(''2024-01-01'')
            GROUP BY transactionid
        )
        SELECT DISTINCT
            t.paymentmethodid,
            p.payment_methods,
            description,
            type
        FROM cdp.public.transactionpaymentmethodxref t
        JOIN payment_list p
            ON t.transactionid = p.transactionid
        LEFT JOIN cdp.public.paymentmethod pm on t.paymentmethodid = pm.id
        WHERE DATE(t.transactiontimestamp) >= DATE(''2024-01-01'')
        ORDER BY 1
    ),
    final_table as
    (
        select 
        paymentmethodid, 
        payment_methods,
        abs(to_number(hash(ifnull(payment_methods, '''')))) as payments_hash_key,
        description, 
        type 
        from jcrew_payment_method
        
        union
        
        select 
        paymentmethodid, 
        payment_methods,
        abs(to_number(hash(ifnull(payment_methods, '''')))) as payments_hash_key,
        description, 
        type 
        from madewell_payment_method
        
        union
        
        select
        null,
        null,
        abs(to_number(hash(ifnull(null, '''')))),
        null,
        null
    )
    
    select
    *
    from
    final_table
    qualify row_number() over (partition by paymentmethodid, payment_methods, payments_hash_key order by description, type) = 1;

    RETURN ''Table RPT."Transaction - Attributes Adhoc" created successfully.'';
END;
';
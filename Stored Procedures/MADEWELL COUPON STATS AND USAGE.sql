CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_MADEWELL_COUPON_STATS_AND_USAGE()
RETURNS VARCHAR(100)
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN

create or replace TABLE Temp."MADEWELL COUPON STATS AND USAGE" (
	"Issue Date Id" NUMBER(38,0),
	"Brand" VARCHAR(10),
	"Redemption Brand" VARCHAR(10),
	"Loyalty Tier" VARCHAR(100),
	"Brand Sort" NUMBER(38,0),
	"Code" VARCHAR(200),
	"Reward Name" VARCHAR(200),
	"Status" VARCHAR(10),
	"Loyalty Coupon Id" NUMBER(38,0),
	"Expiration Date Id" NUMBER(38,0),
	"Used Date Id" NUMBER(38,0),
	"Transaction Date Id" NUMBER(38,0),
	"Employee Flag" NUMBER(3,0),
	"Organization Id" VARCHAR(20),
	"Days to Usage" NUMBER(38,0),
	"Distribution Channel" VARCHAR(16777216),
    "Status Type" NUMBER(4, 0),
	"DMD Revenue" FLOAT,
	"DMD Units" NUMBER(38,0),
	"DMD Cost Basis" FLOAT,
	"Rewards Amount" FLOAT,
	"Transactions" VARCHAR(200)
);

INSERT INTO Temp."MADEWELL COUPON STATS AND USAGE"(
	"Issue Date Id",
	"Brand",
    "Redemption Brand",
	"Loyalty Tier",
	"Brand Sort",
	"Code",
	"Reward Name",
	"Status",
	"Loyalty Coupon Id",
	"Expiration Date Id",
	"Used Date Id",
	"Transaction Date Id",
    "Organization Id",
    "Employee Flag",
	"Days to Usage",
	"Distribution Channel",
    "Status Type",
	"DMD Revenue",
	"DMD Units",
	"DMD Cost Basis",
	"Rewards Amount",
	"Transactions"
) 



with mw_final_unique_loyalty AS (
    SELECT
        DATE as snapshot_date
        ,fiscalyear
        ,fiscalweek
        ,loyalty_id as external_customer_id
        ,loyalty_tier as top_tier_name
    FROM rpt.customer_snapshot_tier
),

DMD_TRANS AS (
    SELECT transactionid
        ,ts.mastercustomerid
        ,SUBSTR(ts.c_loyaltyflag, 5) AS c_loyaltyflag
        ,ts.c_loyaltytier
        ,transactiontimestampfk as transactiondate
        ,CASE WHEN o.type = ''Digital'' THEN ''Direct'' WHEN o.type = ''Physical'' THEN ''Retail'' END as channel
        ,o.c_brand
        ,OO."Id" AS "Organization Id"
        ,CASE WHEN (c.c_employeeflag = ''Y'' and c.c_employeeenddate is not NULL) THEN 1
            ELSE 0 END AS "Employee Flag"
        ,case C_STATUSTYPE when ''New'' then 1 when ''Continuing'' then 2 when ''Reactivated'' then 3 end as C_STATUSTYPE
        ,sum(salerevenue) AS salerevenue
        ,sum(quantity) AS quantity
        ,sum(costbasis) AS costbasis
        ,max(c_rewardsredeemed) AS rewards,
    FROM cdp.PUBLIC.transactionsummary ts
    JOIN cdp.public.customersummary c on ts.mastercustomerid = c.mastercustomerid
    JOIN cdp.PUBLIC.organizationsummary o on ts.organizationid = o.id
    JOIN RPT."ORGANIZATION SUMMARY" OO on ts.organizationid = OO.organizationid
    WHERE ts.subtype IN (
            ''Shipped''
            ,''Demand''
            )
    and ts.transactiontimestampfk >= 20210904
    GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
),

ALL_REWARD AS
(
    SELECT 
      DISTINCT ORDER_ID,
      EXTERNAL_CUSTOMER_ID,
      LOYALTY_CUSTOMER_ID, 
      TRANSACTION_DATE,
      REWARD_CODE AS REWARD_CODE,
      NULL AS POS_CODE
    FROM
      (
        SELECT 
          ORDER_ID,
          EXTERNAL_CUSTOMER_ID,
          LOYALTY_CUSTOMER_ID, 
          TRANSACTION_DATE,
          type,
          TRIM(t.VALUE) AS REWARD_CODE
        FROM
          "LOYALTY"."MW_PRD"."PRD_MW_EVENTS",
        LATERAL SPLIT_TO_TABLE(REWARD_CODE, '','') t
      ) a
    WHERE ORDER_ID IS NOT NULL
    AND REWARD_CODE IS NOT NULL
    AND type = ''purchase''
    GROUP BY ALL

    UNION

    SELECT 
      DISTINCT ORDER_ID,
      EXTERNAL_CUSTOMER_ID,
      LOYALTY_CUSTOMER_ID, 
      TRANSACTION_DATE,
      REWARD_CODE,
      POS_CODE
    FROM
      (
        SELECT 
          DISTINCT ORDER_ID,
          EXTERNAL_CUSTOMER_ID,
          LOYALTY_CUSTOMER_ID, 
          TRANSACTION_DATE,
          TYPE,
          TRIM(L.VALUE) AS POS_CODE,
          TRIM(T.VALUE) AS REWARD_CODE
        FROM
          "LOYALTY"."MW_PRD"."PRD_MW_EVENTS",
          LATERAL SPLIT_TO_TABLE(OFFERS_REDEEMED, '','') T,
          LATERAL SPLIT_TO_TABLE(OFFER_POS_CODE, '','') L
          WHERE T.INDEX = L.INDEX
      )
    WHERE ORDER_ID IS NOT NULL
    AND REWARD_CODE IS NOT NULL
    AND TYPE = ''purchase''
),

PRD_MW_COUPONS AS (
    select
    distinct
    Code,
    POS_CODE,
    STATUS,
    LOYALTY_COUPON_ID,
    TO_NUMBER(TO_VARCHAR(REDEEMED_AT, ''YYYYMMDD'')) AS REDEEMED_AT,
    TO_NUMBER(TO_VARCHAR(USED_AT, ''YYYYMMDD'')) AS USED_AT,
    EXTERNAL_CUSTOMER_ID,
    LOYALTY_CUSTOMER_ID,
    TO_NUMBER(TO_VARCHAR(EXPIRES_AT, ''YYYYMMDD'')) AS EXPIRES_AT,
    DATEDIFF(''day'', REDEEMED_AT, USED_AT) as "Days to Usage"
    from
    LOYALTY.MW_PRD.PRD_MW_COUPONS
),

PRE_EVENTS_MAPPING AS
(
    SELECT 
    DISTINCT 
    rewards
    ,distr_chan
    ,transactionid
    ,BRAND
    FROM LOYALTY.JC_PRD.T_LOY_TRANS_REWARDS
    WHERE ORDERDATE <= ''20230803''
),

USED_COUPONS_AFTER_NOV2023 AS
(
    SELECT 
    	rd.ID AS "Issue Date Id"
    	,''Madewell'' AS "Brand"
        ,TS.c_brand AS "Redemption Brand"
        ,COALESCE(CSU.TOP_TIER_NAME, ''Non-Loyalty'') AS "Loyalty Tier"
        ,COALESCE(C."CODE", R.ORDER_ID) AS "Code"
        ,COALESCE(C.POS_CODE, R.POS_CODE) AS "Reward Name"
        ,C."STATUS" AS "Status"
        ,C.LOYALTY_COUPON_ID AS "Loyalty Coupon Id"
        ,EXPIRES_AT AS "Expiration Date Id"
        ,USED_AT AS "Used Date Id"
        ,td.ID AS "Transaction Date Id"
        ,"Organization Id"
        ,"Employee Flag"
        ,"Days to Usage"
        ,TS.channel AS "Distribution Channel"
        ,C_STATUSTYPE AS "Status Type"
        ,SUM(CASE WHEN R.REWARD_CODE IS NOT NULL THEN TS.SALEREVENUE END) AS "DMD Revenue"
    	,SUM(CASE WHEN R.REWARD_CODE IS NOT NULL THEN TS.QUANTITY END) AS "DMD Units"
    	,SUM(CASE WHEN R.REWARD_CODE IS NOT NULL THEN TS.COSTBASIS END) AS "DMD Cost Basis"
    	,SUM(CASE WHEN R.REWARD_CODE IS NOT NULL THEN TS.Rewards END) AS "Rewards Amount"
    	,TS.TRANSACTIONID AS "Transaction ID"
    FROM ALL_REWARD R
    LEFT JOIN PRD_MW_COUPONS C ON C.LOYALTY_CUSTOMER_ID = R.LOYALTY_CUSTOMER_ID AND C.EXTERNAL_CUSTOMER_ID = R.EXTERNAL_CUSTOMER_ID AND C.code = R.REWARD_CODE
    LEFT JOIN cdp.public.timesummary rd ON C.REDEEMED_AT = rd.id
    LEFT JOIN mw_final_unique_loyalty CSU ON C.EXTERNAL_CUSTOMER_ID = csu.EXTERNAL_CUSTOMER_ID AND rd.fiscalyear = csu.fiscalyear AND rd.fiscalweek = csu.fiscalweek
    LEFT JOIN DMD_TRANS TS ON R.ORDER_ID = TS.TRANSACTIONID AND R.EXTERNAL_CUSTOMER_ID = TS.C_LOYALTYFLAG
    LEFT JOIN cdp.public.timesummary td ON DATE(R.transaction_date) = DATE(td.dateinunix)
    LEFT OUTER JOIN cdp.PUBLIC.customersummary cs ON ts.mastercustomerid = cs.mastercustomerid
    GROUP BY ALL
),


USED_COUPONS_BEFORE_NOV2023 AS
(
    SELECT
    rd.ID AS "Issue Date Id"
	,''Madewell'' AS "Brand"
    ,TS.c_brand AS "Redemption Brand"
    ,COALESCE(CSU.TOP_TIER_NAME, ''Non-Loyalty'') AS "Loyalty Tier"
    ,C."CODE" AS "Code"
    ,C.POS_CODE AS "Reward Name"
    ,C."STATUS" AS "Status"
    ,C.LOYALTY_COUPON_ID AS "Loyalty Coupon Id"
    ,EXPIRES_AT AS "Expiration Date Id"
    ,USED_AT AS "Used Date Id"
    ,transactiondate AS "Transaction Date Id"
    ,"Organization Id"
    ,"Employee Flag"
    ,"Days to Usage"
    ,TS.channel AS "Distribution Channel"
    ,C_STATUSTYPE AS "Status Type"
    ,SUM(CASE WHEN R.REWARDS IS NOT NULL THEN TS.SALEREVENUE END) AS "DMD Revenue"
    ,SUM(CASE WHEN R.REWARDS IS NOT NULL THEN TS.QUANTITY END) AS "DMD Units"
    ,SUM(CASE WHEN R.REWARDS IS NOT NULL THEN TS.COSTBASIS END) AS "DMD Cost Basis"
    ,SUM(CASE WHEN R.REWARDS IS NOT NULL THEN TS.Rewards END) AS "Rewards Amount"
    ,TS.TRANSACTIONID AS "Transaction ID"
    FROM PRD_MW_COUPONS C
    INNER JOIN PRE_EVENTS_MAPPING R ON lower(C."CODE") = lower(R.REWARDS)
    JOIN cdp.public.timesummary rd ON C.REDEEMED_AT = rd.id
    LEFT JOIN mw_final_unique_loyalty CSU ON C.EXTERNAL_CUSTOMER_ID = csu.EXTERNAL_CUSTOMER_ID AND rd.fiscalyear = csu.fiscalyear AND rd.fiscalweek = csu.fiscalweek
    LEFT JOIN DMD_TRANS TS ON R.TRANSACTIONID = TS.TRANSACTIONID 
    GROUP BY ALL
),

COUPONS_WITHOUT_TRANS AS
(
    WITH MAPPED AS
    (
        select "Code" from USED_COUPONS_AFTER_NOV2023
        union
        select "Code" from USED_COUPONS_BEFORE_NOV2023
    )
    SELECT
    *
    FROM
    PRD_MW_COUPONS C1
    WHERE NOT EXISTS(
        SELECT
        1
        from
        MAPPED C2
        WHERE C2."Code" = C1.Code
    )
),

COUPON_USED_BUT_NO_TRANSACTION AS
(
    SELECT 
        DISTINCT
    	rd.ID AS "Issue Date Id"
    	,''Madewell'' AS "Brand"
        ,NULL AS "Redemption Brand"
        ,COALESCE(CSU.TOP_TIER_NAME, ''Non-Loyalty'') AS "Loyalty Tier"
        ,C."CODE" AS "Code"
        ,C.POS_CODE AS "Reward Name"
        ,C."STATUS" AS "Status"
        ,C.LOYALTY_COUPON_ID AS "Loyalty Coupon Id"
        ,EXPIRES_AT AS "Expiration Date Id"
        ,USED_AT AS "Used Date Id"
        ,CASE WHEN USED_AT <= ''20230803'' THEN USED_AT ELSE NULL END AS "Transaction Date Id"
        ,NULL AS "Organization Id"
        ,0 AS "Employee Flag"
        ,"Days to Usage"
        ,NULL AS "Distribution Channel"
        ,NULL AS "Status Type"
        ,NULL AS "DMD Revenue"
        ,NULL AS "DMD Units"
        ,NULL AS "DMD Cost Basis"
        ,NULL AS "Rewards Amount"
        ,NULL AS "Transaction ID"
    FROM COUPONS_WITHOUT_TRANS C
    JOIN cdp.public.timesummary rd ON C.REDEEMED_AT = rd.id
    LEFT JOIN mw_final_unique_loyalty CSU ON C.EXTERNAL_CUSTOMER_ID = csu.EXTERNAL_CUSTOMER_ID AND rd.fiscalyear = csu.fiscalyear AND rd.fiscalweek = csu.fiscalweek
)


SELECT
"Issue Date Id"
,"Brand"
,"Redemption Brand"
,"Loyalty Tier"
,CASE 
    WHEN "Brand" = ''Madewell''
        THEN 3
    END AS "Brand Sort"
,"Code"
,"Reward Name"
,"Status"
,"Loyalty Coupon Id"
,"Expiration Date Id"
,"Used Date Id"
,"Transaction Date Id"
,"Organization Id"
,coalesce("Employee Flag", 0) AS "Employee Flag"
,"Days to Usage"
,"Distribution Channel"
,"Status Type"
,"DMD Revenue"
,"DMD Units"
,"DMD Cost Basis"
,"Rewards Amount"
,"Transaction ID"
FROM 
USED_COUPONS_BEFORE_NOV2023

UNION

SELECT
"Issue Date Id"
,"Brand"
,"Redemption Brand"
,"Loyalty Tier"
,CASE 
    WHEN "Brand" = ''Madewell''
        THEN 3
    END AS "Brand Sort"
,"Code"
,"Reward Name"
,"Status"
,"Loyalty Coupon Id"
,"Expiration Date Id"
,"Used Date Id"
,"Transaction Date Id"
,"Organization Id"
,coalesce("Employee Flag", 0) AS "Employee Flag"
,"Days to Usage"
,"Distribution Channel"
,"Status Type"
,"DMD Revenue"
,"DMD Units"
,"DMD Cost Basis"
,"Rewards Amount"
,"Transaction ID"
FROM
USED_COUPONS_AFTER_NOV2023

UNION

SELECT 
"Issue Date Id"
,"Brand"
,"Redemption Brand"
,"Loyalty Tier"
,CASE 
    WHEN "Brand" = ''Madewell''
        THEN 3
    END AS "Brand Sort"
,"Code"
,"Reward Name"
,"Status"
,"Loyalty Coupon Id"
,"Expiration Date Id"
,"Used Date Id"
,"Transaction Date Id"
,"Organization Id"
,coalesce("Employee Flag", 0) AS "Employee Flag"
,"Days to Usage"
,"Distribution Channel"
,"Status Type"
,"DMD Revenue"
,"DMD Units"
,"DMD Cost Basis"
,"Rewards Amount"
,"Transaction ID"
FROM
COUPON_USED_BUT_NO_TRANSACTION;

DROP TABLE IF EXISTS RPT."MADEWELL COUPON STATS AND USAGE";

ALTER TABLE Temp."MADEWELL COUPON STATS AND USAGE" RENAME TO RPT."MADEWELL COUPON STATS AND USAGE";

RETURN ''RPT."MADEWELL COUPON STATS AND USAGE" created or replaced successfully'';
END;
';
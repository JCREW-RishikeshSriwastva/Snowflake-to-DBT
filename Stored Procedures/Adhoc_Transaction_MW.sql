CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_ADHOC_TRANSACTION_MW()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN 
CREATE OR REPLACE TABLE RPT."Adhoc_Transaction_MW"
AS
WITH CTE_Rewards AS (
    SELECT
        DISTINCT ORDER_ID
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
    WHERE
        ORDER_ID IS NOT NULL
        AND REWARD_CODE IS NOT NULL
        AND type = ''purchase''
    GROUP BY
        ALL
),
CUSTOM AS (
    select
        distinct ids."Customer Id" AS "Master Customer Key",
        min(
            TO_NUMBER(TO_CHAR(c.c_loyaltysignupdate, ''YYYYMMDD''))
        ) as min_loyalty_signup_date,
        max(
            TO_NUMBER(TO_CHAR(c.c_loyaltysignupdate, ''YYYYMMDD''))
        ) as max_loyalty_signup_date
    from
        cdp.public.mastercustomer as mc
        left join cdp.public.customer as c on c.id = mc.customerid
        join rpt.mastercustomer_ids ids on mc.mastercustomerid = ids.mastercustomerid
        and ids."Source" = 1
    where
        mc.mastercustomerid <> ''-1''
    group by
        1
),
last_fw_end_date as (
    select
        max(date(dateinunix)) as last_completed_fw_end
    from
        cdp_jc.public.timesummary
    where
        fiscalyear >= 2024
        and dateinunix < current_date()
        and fiscaldayofweek = 7
),
loyalty_signups as
(
    select distinct
        l.* exclude brand,
        cal.fiscalyear,
        cal.fiscalweek,
        mc.mastercustomerid,
        ''MW'' as brand
    from 
        (select *
        from loyalty.mw_prd.prd_mw_customers
        where status = ''active''
            and loyalty_customer_id not in (select loyalty_customer_id from loyalty.mw_prd.prd_mw_delete UNION select victim_loyalty_customer_id from loyalty.mw_prd.prd_mw_merge)
        qualify max(date(record_created_date)) over (partition by external_customer_id) = date(record_created_date)) as l
    left join cdp.public.customer as c on c.c_loyaltyid = l.external_customer_id
    left join cdp.public.mastercustomer as mc on mc.customerid = c.id
    left join cdp.public.timesummary as cal on date(cal.dateinunix) = date(l.enrolled_at)
    where (cal.fiscalyear >= 2024 and date(cal.dateinunix) <= (select last_completed_fw_end from last_fw_end_date))
        and l.channel = ''online''
),

welcome_bounces as
(
select distinct 
    emailaddress, 
    ''Y'' as mw_welcome_bounce_flag 
from cdp_prod.raw.mw_bounces 
where sendid in 
    (select distinct sendid 
    from cdp_prod.raw.mw_sendjobs 
    where emailname in (''Welcome_1_MW_2025_T1'',''MW_Welcome_Dynamic_T2'',''MW_Welcome_Dynamic_T3'',''MW_Welcome_Dynamic_T4_NonPurc'',''2024_MW_Welcome_T1_CallCenter'',''2024_MW_Welcome_T1_Footer'',''2024_MW_Welcome_T1_InsiderWeb'',
                        ''2024_MW_Welcome_T1_Resale'',''2024_MW_Welcome_T1_StorePOS'',''2024_MW_Welcome_T1_Sweeps'',''2024_MW_Welcome_T2'',''2024_MW_Welcome_T3'',''2024_MW_Welcome_T4'',''LoyaltyWelcome_SignedUpCallCe'',
                        ''LoyaltyWelcome_SignedUpInStor'',''LoyaltyWelcome_SignedUpOnline''))
),
enrollments as
(
    select distinct
        l.*,
        case when b.mw_welcome_bounce_flag = ''Y'' then ''Y'' else ''N'' end as welcome_bounce_flag
    from loyalty_signups as l
    left join welcome_bounces as b on UPPER(b.emailaddress) = UPPER(l.email)
    order by l.mastercustomerid, l.external_customer_id
),

remove_duplicates as (
    select
        *,
        case when welcome_bounce_flag = ''N'' then ''N'' else ''Y'' end as bot_enrolled_flag
    from
        enrollments qualify row_number() over(
            partition by mastercustomerid
            order by
                enrolled_at desc
        ) = 1
),

bot_enrollment_week_mw as
(
    select
    distinct brand,
    fiscalyear::varchar as fiscalyear,
    lpad(fiscalweek::varchar, 2, ''0'') as fiscalweek
    from
        enrollments
    group by
        all
    having count(
            distinct case
                when welcome_bounce_flag = ''N'' then external_customer_id
                else NULL
            end
        )::float / nullif(count(distinct external_customer_id), 0) < 0.9
),

customersummary as
(
        select
        cs.* exclude (c_loyaltysignupdate, c_loyaltysignupchannel),
        ''ECOMM'' AS c_loyaltysignupchannel,
        case
            when be.fiscalweek is not null
            and bot_enrolled_flag = ''N'' then c_loyaltysignupdate
            when be.fiscalweek is null then c_loyaltysignupdate
        end AS c_loyaltysignupdate
    from
        cdp.public.customersummary cs
        join remove_duplicates fe on fe.mastercustomerid = cs.mastercustomerid
        left join cdp.public.timesummary ts on fe.enrolled_at::date = ts.dateinunix::date
        left join bot_enrollment_week_mw be on ts.fiscalyear = be.fiscalyear and be.fiscalweek = ts.fiscalweek
        
    UNION
    
    SELECT
        cs.* exclude (c_loyaltysignupdate, c_loyaltysignupchannel),
        c_loyaltysignupchannel,
        c_loyaltysignupdate,
    FROM
        CDP.PUBLIC.CUSTOMERSUMMARY CS
    where
        not exists (
            select
                1
            from
                remove_duplicates fe
            where
                fe.mastercustomerid = cs.mastercustomerid
        )
),
promo_code as (
    SELECT
        T.SOURCETRANSACTIONITEMNUMBER,
        TIM.MESSAGEID,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.SALEREVENUE / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE SALEREVENUE
        END AS P_SALEREVENUE,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.Quantity / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE QUANTITY
        END AS P_QUANTITY,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.COSTBASIS / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE COSTBASIS
        END AS P_COSTBASIS,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.SHIPPINGCOST / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE SHIPPINGCOST
        END AS P_SHIPPINGCOST,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.OTHERCOST / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE OTHERCOST
        END AS P_OTHERCOST,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.Quantity / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE OTHERREVENUE
        END AS P_OTHERREVENUE,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.COSTBASIS / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE DISCOUNT
        END AS P_DISCOUNT,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.SHIPPINGCOST / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE C_LOYALTYPOINTSREDEEMED
        END AS PC_LOYALTYPOINTSREDEEMED,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.SHIPPINGCOST / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE C_LOYALTYPOINTSEARNED
        END AS PC_LOYALTYPOINTSEARNED,
        CASE
            WHEN Tim.MESSAGEID IS NOT NULL THEN T.OTHERCOST / COUNT(TIM.MESSAGEID) OVER (
                PARTITION BY T.SOURCETRANSACTIONITEMNUMBER,
                TRANSACTIONID
            )
            ELSE SHIPPINGREVENUE
        END AS P_SHIPPINGREVENUE
    FROM
        CDP.PUBLIC.TRANSACTIONSUMMARY T
        JOIN CDP.PUBLIC.TIMESUMMARY TS ON TO_DATE(TS.DATEINUNIX) = TO_DATE(T.TRANSACTIONTIMESTAMP)
        AND TS.FISCALYEAR >= 2023
        LEFT JOIN CDP.PUBLIC.TRANSACTIONITEMMESSAGEXREF AS TIM ON T.SOURCETRANSACTIONITEMNUMBER = TIM.SOURCETRANSACTIONITEMNUMBER
),
payment_info as
(
    SELECT
        transactionid,
        LISTAGG(DISTINCT paymentmethodid, '','') WITHIN GROUP (ORDER BY paymentmethodid) AS "Hash Key - Payment"
    FROM cdp.public.transactionpaymentmethodxref
    WHERE DATE(transactiontimestamp) >= DATE(''2024-01-01'')
    GROUP BY transactionid
),
CTE AS (
    SELECT
        NULL AS SOURCETRANSACTIONITEMNUMBER,
        PCD.MESSAGEID AS "Promo Code",
        MD5(TS.MastercustomerID || TRANSACTIONDATE) AS "Loyalty Key",
        TO_NUMBER(TO_VARCHAR(TransactionDate, ''YYYYMMDD'')) AS "Transaction Date",
        ORGANIZATIONID AS "Organization ID",
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL(TO_VARCHAR(c_productsummary.PARENTPRODUCTID), '''') || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.C_CONSTRUCTION), '''') || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.C_LABEL), '''') || ''|'' || IFNULL(
                        TO_VARCHAR(
                            CASE
                                WHEN c_productsummary.c_marketplaceFlag = ''T'' THEN ''Yes''
                                ELSE ''No''
                            END
                        ),
                        ''''
                    ) || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.C_MERCHFIT), '''') || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.C_OCCASION), '''') || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.C_PATTERN), '''') || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.C_PRICEPOSITION), '''') || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.BRANDNAME), '''') || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.DESCRIPTION), '''') || ''|'' || IFNULL(
                        TO_VARCHAR(c_productsummary.C_SUSTAINABILITY),
                        ''''
                    ) || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.COLOR), '''') || ''|'' || IFNULL(TO_VARCHAR(c_productsummary.IMAGEURL), '''') || ''|'' || IFNULL(
                        TO_VARCHAR(c_productcategorysummary.level1name),
                        ''''
                    ) || ''|'' || IFNULL(
                        TO_VARCHAR(c_productcategorysummary.level2name),
                        ''''
                    ) || ''|'' || IFNULL(
                        TO_VARCHAR(c_productcategorysummary.level3name),
                        ''''
                    ) || ''|'' || IFNULL(
                        TO_VARCHAR(c_productcategorysummary.level4name),
                        ''''
                    ) || ''|'' || IFNULL(
                        TO_VARCHAR(c_productcategorysummary.level5name),
                        ''''
                    )
                )
            )
        ) AS "Product ID",
        TS.TRANSACTIONID AS "Transaction ID",
        CASE
            WHEN C_FPMDITEM = ''F'' THEN ''Full Price''
            WHEN C_FPMDITEM = ''P'' THEN ''Promotion''
            WHEN C_FPMDITEM = ''M'' THEN ''Markdown''
        END AS "Price Type",
        ids."Customer Id" AS "Master Customer Key",
        SUM(P_SALEREVENUE) AS "Sale Revenue",
        SUM(P_OTHERREVENUE) AS "Other Revenue",
        SUM(P_DISCOUNT) AS "Discount",
        SUM(P_OTHERCOST) AS "Other Cost",
        SUM(P_SHIPPINGCOST) AS "Shipping Cost",
        SUM(P_QUANTITY) AS "Quantity",
        SUM(P_COSTBASIS) AS "Cost Basis",
        SUM(PC_LOYALTYPOINTSREDEEMED) AS "Loyalty Points Redeemed",
        SUM(PC_LOYALTYPOINTSEARNED) AS "Loyalty Points Earned",
        SUM(P_SHIPPINGREVENUE) AS "Shipping Revenue",
        SUM(TS.SALEREVENUE) AS "Promo Sale Revenue",
        SUM(TS.OTHERREVENUE) AS "Promo Other Revenue",
        SUM(TS.DISCOUNT) AS "Promo Discount",
        SUM(TS.OTHERCOST) AS "Promo Other Cost",
        SUM(TS.SHIPPINGCOST) AS "Promo Shipping Cost",
        SUM(TS.QUANTITY) AS "Promo Quantity",
        SUM(TS.COSTBASIS) AS "Promo Cost Basis",
        SUM(TS.C_LOYALTYPOINTSREDEEMED) AS "Promo Loyalty Points Redeemed",
        SUM(TS.C_LOYALTYPOINTSEARNED) AS "Promo Loyalty Points Earned",
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL(TO_VARCHAR(C_STATUSTYPE), '''') || ''|'' || IFNULL(TO_VARCHAR(C_STATUSTYPEFM), '''') || ''|'' || IFNULL(TO_VARCHAR(C_STATUSTYPEFQ), '''') || ''|'' || IFNULL(TO_VARCHAR(C_STATUSTYPEFY), '''') || ''|''
                )
            )
        ) AS "Hash Key - Status Type",
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL(TO_VARCHAR(TS.C_LOYALTYFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(C_LOYALTYPOINTSREDEEMEDFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(TS.C_LOYALTYTIER), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSPOSCODES), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSREDEEMED), '''') || ''|'' || IFNULL(TO_VARCHAR(C_OFFERSREDEEMEDFLAG), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSCODES), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSREDEEMED), '''') || ''|'' || IFNULL(TO_VARCHAR(C_REWARDSREDEEMEDFLAG), '''') || ''MW''
                )
            )
        ) AS "Hash Key - Loyalty",
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL(TO_VARCHAR(TS.SUBTYPE), '''') || ''|'' || IFNULL(TO_VARCHAR(C_DIRECTRETURNSTORE), '''') || ''|'' || IFNULL(TO_VARCHAR(C_DEVICETYPE), '''') || ''|''
                )
            )
        )::NUMBER(38,0) AS "Hash Key - Transaction Attributes",
        coalesce(C_SOURCE, '''') AS "Source",
        CASE
            WHEN TS.ID < ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''EMAIL'') THEN ''EMAIL''
            WHEN TS.ID < ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''SMS'') THEN ''SMS''
            WHEN TS.ID < ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''DISPLAY'') THEN ''DISPLAY''
            WHEN TS.ID < ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''PAID SEARCH'') THEN ''PAID SEARCH''
            WHEN TS.ID < ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''SOCIAL'') THEN ''SOCIAL''
            WHEN TS.ID >= ''20230528''
            AND CONTAINS (
                C_INITIATIVE,
                ''YOUTUBE''
            ) THEN ''DISPLAY''
            WHEN TS.ID >= ''20230528''
            AND C_LASTTOUCHCHANNEL IN (
                ''CPC'',
                ''PAID_SEARCH'',
                ''(UNLINKED SA360 ACCOUNT)'',
                ''PAID SEARCH''
            ) THEN ''PAID SEARCH''
            WHEN C_CAMPAIGN IN (''AFFI0001'', ''MWAFFI00001'') THEN ''AFFILIATE''
            WHEN C_SOURCE in (''AFFILIATE'') THEN ''AFFILIATE''
            WHEN C_LASTTOUCHCHANNEL IN (''AFFILIATE'', ''AFFILIATES'') THEN ''AFFILIATE''
            WHEN C_CAMPAIGN = ''PASSWORD-RESET-EMAIL'' THEN ''REFERRAL''
            WHEN C_CAMPAIGN = ''2024_JC_WEBAPPPASSWORDLESSLOGIN_US_EMSL'' THEN ''REFERRAL''
            WHEN C_SOURCE IN (''TALKABLE'') THEN ''REFERRAL''
            WHEN TS.ID >= ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''EMAIL'', ''EMAILL'') THEN ''EMAIL''
            WHEN TS.ID >= ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''SMS'', ''TEXT'') THEN ''SMS''
            WHEN TS.ID >= ''20230528''
            AND C_CAMPAIGN IN (''SMS_OPTIN'') THEN ''SMS''
            WHEN TS.ID >= ''20230528''
            AND C_SOURCE IN (''ATTENTIVE'') THEN ''SMS''
            WHEN TS.ID >= ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''DISPLAY'', ''VIDEO'') THEN ''DISPLAY''
            WHEN TS.ID >= ''20230528''
            AND C_SOURCE IN (''DBM'') THEN ''DISPLAY''
            WHEN TS.ID >= ''20230528''
            AND C_LASTTOUCHCHANNEL IN (''SOCIAL'', ''PARTNERSHIP'', ''PAID'') THEN ''SOCIAL''
            WHEN TS.ID >= ''20230528''
            AND C_SOURCE IN (
                ''PINTEREST'',
                ''REDDIT'',
                ''SNAPCHAT'',
                ''YOUTUBE'',
                ''FACEBOOK'',
                ''INSTAGRAM'',
                ''TIKTOK'',
                ''MESSENGER'',
                ''DHGALLERIES'',
                ''DASHHUDSON'',
                ''DASH HUDSON''
            ) THEN ''SOCIAL''
            WHEN TS.ID >= ''20230528''
            AND (
                (
                    C_SOURCE = ''(DIRECT)''
                    AND C_LASTTOUCHCHANNEL IN (''(NOT SET)'', ''(NONE)'')
                )
            ) THEN ''DIRECT''
            WHEN C_DEVICETYPE = ''APP'' THEN ''APP''
            WHEN C_LASTTOUCHCHANNEL IN (
                ''NATURAL SEARCH'',
                ''ORGANIC SEARCH'',
                ''ORGANIC'',
                ''SEO''
            ) THEN ''SEO''
            WHEN C_LASTTOUCHCHANNEL = ''REFERRAL''
            AND (
                C_SOURCE ILIKE ''%YOUTUBE%''
                OR C_SOURCE ILIKE ''%FACEBOOK%''
                OR C_SOURCE ILIKE ''%PINTEREST%''
                OR C_SOURCE ILIKE ''%REDDIT%''
                OR C_SOURCE ILIKE ''%INSTAGRAM%''
                OR C_SOURCE ILIKE ''%SNAPCHAT%''
            ) THEN ''SOCIAL''
            WHEN C_LASTTOUCHCHANNEL = ''SHARE'' THEN ''REFERRAL''
            WHEN C_LASTTOUCHCHANNEL = ''REFERRAL''
            AND (
                C_SOURCE NOT ILIKE ''%YOUTUBE%''
                AND C_SOURCE NOT ILIKE ''%FACEBOOK%''
                AND C_SOURCE NOT ILIKE ''%PINTEREST%''
                AND C_SOURCE NOT ILIKE ''%REDDIT%''
                AND C_SOURCE NOT ILIKE ''%INSTAGRAM%''
                AND C_SOURCE NOT ILIKE ''%SNAPCHAT%''
            ) THEN ''REFERRAL''
            WHEN C_SOURCE IN (
                ''NARVAR'',
                ''SHEERID_SHOPPERS'',
                ''STOREQRCODE'',
                ''THREDUP'',
                ''BRANCH'',
                ''ASSOCIATE''
            ) THEN ''REFERRAL''
            WHEN C_LASTTOUCHCHANNEL IN (''MBL DTS'', ''WEB DTS'', ''DIRECT'') THEN ''DIRECT''
            WHEN C_LASTTOUCHCHANNEL IN (''APP DTS'') THEN ''APP''
            WHEN C_LASTTOUCHCHANNEL IN (
                ''INTERNAL'',
                ''OTHER'',
                ''(OTHER)'',
                ''MISC'',
                ''OC NOT CAPTURED''
            ) THEN ''OC NOT CAPTURED''
            WHEN C_LASTTOUCHCHANNEL IN (''CUSTOMER SERVICE CHANNEL'') THEN ''CUSTOMER SERVICE CHANNEL''
            ELSE ''OTHER''
        END AS "Channel",
        CASE
            WHEN "Channel" IN (
                ''EMAIL'',
                ''SMS'',
                ''DIRECT'',
                ''REFERRAL'',
                ''SEO'',
                ''APP'',
                ''CUSTOMER SERVICE CHANNEL'',
                ''OC NOT CAPTURED'',
                ''ORGANIC SEARCH''
            ) THEN ''FREE''
            WHEN "Channel" IN (''AFFILIATE'', ''PAID SEARCH'', ''SOCIAL'', ''DISPLAY'') THEN ''PAID''
            ELSE ''FREE''
        END AS "Channel Type",
        CASE
            WHEN "Channel" IN (''EMAIL'', ''SMS'') THEN ''EMAIL + SMS''
            WHEN "Channel" IN (''DIRECT'', ''REFERRAL'', ''ORGANIC SEARCH'', ''SEO'') THEN ''ORGANIC CHANNELS''
            WHEN "Channel" IN (''CUSTOMER SERVICE CHANNEL'', ''OC NOT CAPTURED'') THEN ''OTHER''
            ELSE "Channel"
        END AS "Channel Sub Type",
        CASE
            WHEN "Channel" = ''SEO'' THEN ''Other''
            WHEN "Channel" = ''OTHER'' THEN ''Other''
            WHEN "Channel" = ''UNASSIGNED'' THEN ''Other''
            WHEN "Channel" = ''OC NOT CAPTURED'' THEN ''Other''
            WHEN "Channel" = ''DISPLAY'' THEN ''Other''
            WHEN "Channel" = ''DIRECT'' THEN ''Other''
            WHEN "Channel" = ''APP'' THEN ''Other''
            WHEN "Channel" = ''CUSTOMER SERVICE CHANNEL'' THEN ''Other''
            WHEN "Channel" = ''EMAIL''
            AND C_CAMPAIGN IN (
                ''RETURNCONFIRMATION_CONTACTUS'',
                ''MW_ORDER_SHIPPED'',
                ''MW_INVENTORY_CANCEL'',
                ''MW_CUSTOMERCANCEL'',
                ''MW_STORE_PICKUP'',
                ''EGC'',
                ''MW_THREDUP_EGC'',
                ''MW_EGC'',
                ''REVIEW_APPROVED'',
                ''20211207_JC_FTC_CANCEL'',
                ''PIE'',
                ''20211207_JC_ACCESS_POINT_PICKUP'',
                ''20211207_JC_FTC_DELAY'',
                ''20211207_JC_WAITLIST_CANCEL'',
                ''20211207_JC_ORDER_DELIVERED'',
                ''MW_BROWSE_PDP_W2_LOYALTY_OCT2017''
            ) THEN ''Transactional''
            WHEN "Channel" = ''EMAIL''
            AND C_CAMPAIGN IN (
                ''BLUECORE_W_ABANDONSEARCH_MWEMBR06812'',
                ''BLUECORE_W_BACKINSTOCK_FAVORITES_MWEMBR07131'',
                ''BLUECORE_W_LOWINVENTORY_MWEMBR06808'',
                ''BLUECORE_M_ABANDONBROWSE_T2_MWEMBR06807'',
                ''BLUECORE_W_ABANDONBROWSE_T2_MWEMBR06806'',
                ''BLUECORE_W_ABANDONBROWSE_MWEMBR06804'',
                ''BLUECORE_M_ABANDONCART_ T2_MWEMBR06803'',
                ''BLUECORE_W_ABANDONCART_T2_MWEMBR06802'',
                ''BLUECORE_M_ABANDONCART_MWEMBR06801'',
                ''BLUECORE_W_ABANDONCART_MWEMBR06800'',
                ''BLUECORE_M_PRICEDECREASE_SALE_MWEMBR06888'',
                ''BLUECORE_POSTPURCHASE_MWEMBR03695'',
                ''BLUECORE_W_ABANDONCART_CATCHUP_MWEMBR06798'',
                ''BLUECORE_W_POSTPURCHASE_DENIM_T2_MWEMBR07262'',
                ''BLUECORE_W_PRICEDECREASE_SALE_MWEMBR06887'',
                ''BLUECORE_W_SMARTCAMPAIGN_MONDAY_MWEMBR06891'',
                ''BLUECORE_W_SMARTCAMPAIGN_SATURDAY_MWEMBR06889'',
                ''BLUECORE_W_BACKINSTOCK_MWEMBR06810'',
                ''MWEMBR06691-LOYALTY_HALFBIRTHDAY'',
                ''MWEMBR02876-MERKLE_LOYALTY_HALFBIRTHDAY_REMINDER'',
                ''MWEMBR02875-MERKLE_LOYALTY_BIRTHDAY_REMINDER'',
                ''MWEMBR03643-LOYALTY_BIRTHDAY'',
                ''MWEMBR04283-LOYALTYPOINTS_REWARDEARNED'',
                ''MWEMBR04284-LOYALTYPOINTS_REWARDEXPIRINGSOON'',
                ''MWEMBR04285-LOYALTYPOINTS_CLOSETOREWARD'',
                ''MWEMBR05602-MW_WELCOME_DYNAMIC_T1_STOREPOS'',
                ''MWEMBR05608-MW_WELCOME_DYNAMIC_T3'',
                ''MWEMBR06503-LOYALTYPOINTS_REWARD1DAYEXPIRATION'',
                ''MWEMBR05601-MW_WELCOME_DYNAMIC_T1_INSIDERWEB'',
                ''MWEMBR07191-20230721_DUAL_ANNIVERSARYOFFER_50PTS'',
                ''MWEMBR07192-20230721_DUAL_ANNIVERSARYOFFER_2XPTS'',
                ''OW_EM_TR_MC_NI_NI_202309_321789_ABANDON_CART_NON_INCENTIVE_EMAILA_BOOMERANG_RTM_US'',
                ''OW_EM_TR_MC_NI_NI_202309_321789_ABANDON_CART_NON_INCENTIVE_EMAILB_BOOMERANG_RTM_US''
            ) THEN ''Trigger''
            WHEN "Channel" = ''EMAIL''
            AND C_CAMPAIGN IN (
                ''MWEMBR06645-20230210_DUAL_REEBOKEXCLUSIVEDROP'',
                ''MWEMBR05697-20220123_W_ACTIVEROUNDUP'',
                ''MWEMBR06055-20220603_ICONTOTE'',
                ''MWEMBR06300-20220923_LOYALTYMIGRATION_REMINDER'',
                ''MWEMBR06326-20221004_50DENIMACTIVATION'',
                ''MWEMBR06606-20230124_W_SPRINGDENIMLAUNCH_V1'',
                ''MWEMBR06607-20230124_W_SPRINGDENIMLAUNCH_V2'',
                ''MWEMBR06623-20230201_MAKERSIGHTS_DENIM'',
                ''MWEMBR06658-20230216_W_INFLUENCERROUNDUP_V1'',
                ''MWEMBR06659-20230216_W_INFLUENCERROUNDUP_V2'',
                ''MWEMBR06824-20230328_MAKERSIGHTS_KNITS'',
                ''MWEMBR06825-20230328_MAKERSIGHTS_SHIRTS'',
                ''MWEMBR06838-20230330_MAKERSIGHTS_ACTIVE'',
                ''MWEMBR07086-20230624_W_FLASHSALEPROMO_LAUNCH_ME'',
                ''MWEMBR07210-20230726_DUAL_MYSTERYOFFER_HIDDEN'',
                ''MWEMBR07277-20230815_W_AUG2NARO'',
                ''MWEMBR07288-20230819_W_REGENCHINOCAPSULE_V1'',
                ''MWEMBR07289-20230819_W_REGENCHINOCAPSULE_V2'',
                ''MWEMBR07364-20230908_W_NIMBLE_WANTNOWWEARNOW'',
                ''MWEMBR07449-20231004_W_SWEATERSHOP'',
                ''MWEMBR07500-20231025_W_NOVNARO'',
                ''MWEMBR07507-20231028_W_SWEATERSHOP'',
                ''MWEMBR07508-20231029_W_NEWARRIVALSREPULSE'',
                ''MWEMBR07540-20231110_DUAL_NOVEOYCOMMS_INSIDERS'',
                ''MWEMBR07553-20231115_W_WANTLISTEDIT2'',
                ''MWEMBR07571-20231125_W_NOKIDHUNGRY'',
                ''MWEMBR06604-20230202_DUAL_REFERAFRIEND'',
                ''MWEMBR06615-20230128_W_RELAXEDTAILORINGBLAZERS'',
                ''MWEMBR06621-20230201_W_KICKOUTDENIM'',
                ''MWEMBR06624-20230202_W_DENIMONDENIM'',
                ''MWEMBR06627-20230204_W_TRENDSUITING''
            ) THEN ''Branding''
            WHEN "Channel" = ''EMAIL''
            AND C_CAMPAIGN IN (
                ''MWEMBR07583-20231127_M_CYBERMONDAY'',
                ''MWEMBR06238-20220901_DUAL_LOYALTY10GIFT'',
                ''MWEMBR07417-20230923_W_LOYALTYPROMO_R4_ME'',
                ''MWEMBR07452-20231005_W_IPDPROMO_LAUNCH'',
                ''MWEMBR07471-20231013_W_40OFFSALE25OFFTOPS_LAUNCH'',
                ''MWEMBR07477-20231015_W_40OFFSALE25OFFTOPS_R1'',
                ''MWEMBR07481-20231017_W_40OFFSALE25OFFTOPS_R2'',
                ''MWEMBR07494-20231022_W_40OFFSALE25OFFTOPS_R4'',
                ''MWEMBR07496-20231024_W_40OFFSALE25OFFTOPS_R5'',
                ''MWEMBR07520-20231102_W_JACKETSBOOTSPROMO_LAUNCH'',
                ''MWEMBR07525-20231104_W_JACKETSBOOTSPROMO_R1'',
                ''MWEMBR07528-20231105_W_JACKETSBOOTSPROMO_R1_ME'',
                ''MWEMBR07535-20231109_W_BLACKFRIDAYLAUNCH'',
                ''MWEMBR07546-20231112_W_DRESSEDUPEASYSHINE_V1'',
                ''MWEMBR07547-20231112_W_DRESSEDUPEASYSHINE_V2'',
                ''MWEMBR07548-20231113_W_BLACKFRIDAY_R1'',
                ''MWEMBR07549-20231111_W_BLACKFRIDAYLAUNCH_ME'',
                ''MWEMBR07552-20231115_W_NEWARRIVALSREPULSE'',
                ''MWEMBR07554-20231116_W_BLACKFRIDAY_R2'',
                ''MWEMBR07558-20231117_DUAL_LOYALTYINSTOREEA'',
                ''MWEMBR07560-20231118_W_BLACKFRIDAY_R3'',
                ''MWEMBR07561-20231118_M_BLACKFRIDAY_R2'',
                ''MWEMBR07563-20231121_W_50OFFTONSOFSALE'',
                ''MWEMBR07566-20231121_W_BLACKFRIDAY_R4'',
                ''MWEMBR07567-20231121_M_BLACKFRIDAY_R3'',
                ''MWEMBR07572-20231123_W_BLACKFRIDAY_R5'',
                ''MWEMBR07573-20231123_M_BLACKFRIDAY_R4'',
                ''MWEMBR07574-20231124_W_BLACKFRIDAY_R6'',
                ''MWEMBR07575-20231124_M_BLACKFRIDAY_R5'',
                ''MWEMBR07577-20231124_W_BLACKFRIDAY_R7'',
                ''MWEMBR07577-20231124_W_BLACKFRIDAY_R7'',
                ''MWEMBR07578-20231124_W_BLACKFRIDAY_R8'',
                ''MWEMBR07579-20231125_W_BLACKFRIDAY_R9'',
                ''MWEMBR07580-20231126_W_BLACKFRIDAY_R10'',
                ''MWEMBR07581-20231126_W_CYBERMONDAY'',
                ''MWEMBR07582-20231127_W_CYBERMONDAY_R1'',
                ''MWEMBR07583-20231127_M_CYBERMONDAY'',
                ''MWEMBR07584-20231127_W_CYBERMONDAY_R2'',
                ''MWEMBR07585-20231127_W_CYBERMONDAY_R3'',
                ''MWEMBR07591-20231127_M_CYBERMONDAY_R1''
            ) THEN ''Promo''
            WHEN "Channel" = ''EMAIL''
            AND C_CAMPAIGN IN (
                ''MMWEMBR07559-20231117_W_SATINHARLOWINTRO_EAAUDIENCE'',
                ''MWEMBR05950-20220420_W_OFFEREXPIRATIONTEST_90DAYS'',
                ''MWEMBR06512-20221210_W_BESTOFBESTSWEATERS_V1'',
                ''MWEMBR06516-20221210_W_BESTOFBESTSWEATERS_V2'',
                ''MWEMBR06523-20221214_W_PARTYDRESSING_V1'',
                ''MWEMBR06524-20221214_W_PARTYDRESSING_V2'',
                ''MWEMBR06549-20221229_W_WINTERWHITES_V1'',
                ''MWEMBR06550-20221229_W_WINTERWHITES_V2'',
                ''MWEMBR06576-20230110_W_RESOLUTIONREVOLUTION_V1'',
                ''MWEMBR06577-20230110_W_RESOLUTIONREVOLUTION_V2'',
                ''MWEMBR06581-20230112_W_BASICSREFRESH_V1'',
                ''MWEMBR06582-20230112_W_BASICSREFRESH_V2'',
                ''MWEMBR06591-20230117_W_RESOLUTIONREVOLUTION_V1'',
                ''MWEMBR06592-20230117_W_RESOLUTIONREVOLUTION_V2'',
                ''MWEMBR07241-20230807_W_CREATIVECHOICE_DRESSES_ME'',
                ''MWEMBR07330-20230829_W_FALLCOLLECTION_LAUNCH'',
                ''MWEMBR07483-20231018_W_ITALIANWOOLCAPSULE'',
                ''MWEMBR07485-20231019_W_SWEATERSTEXTUREFOCUS'',
                ''MWEMBR07491-20231021_W_3RDPARTYFOOTWEAR'',
                ''MWEMBR07523-20231103_W_GIFTGUIDELAUNCH'',
                ''MWEMBR07531-20231107_W_WANTLISTSPOTLIGHTBAGS'',
                ''MWEMBR07534-20231108_W_CREATIVECHOICE_HOLIDAYOUTFITTING'',
                ''MWEMBR07544-20231112_W_WANTLISTREPULSE'',
                ''MWEMBR07538-20231110_W_MILLEDINITALY'',
                ''MWEMBR07550-20231114_W_WINTERCOLLECTION'',
                ''MWEMBR07562-20231119_W_HOLIDAYDRESSING'',
                ''MWEMBR07564-20231120_W_WINTERCAPSULEWARDROBE'',
                ''MWEMBR07568-20231121_W_NEWINDENIM'',
                ''MWEMBR07569-20231122_W_WANTLISTINVESTMENTPIECES'',
                ''MWEMBR07570-20231122_M_OUTERWEARSHOP''
            ) THEN ''Mix''
            WHEN "Channel" = ''EMAIL''
            AND STARTSWITH(C_CAMPAIGN, ''ORDER-'') THEN ''Transactional''
            WHEN "Channel" = ''EMAIL''
            AND C_CAMPAIGN = ''WELCOME''
            AND C_SOURCE = ''BLUECORE'' THEN ''Trigger''
            WHEN "Channel" = ''EMAIL''
            AND C_CAMPAIGN = ''WELCOME_1_MW_OCT2017''
            AND C_SOURCE = ''EMAIL'' THEN ''Trigger''
            WHEN "Channel" = ''EMAIL''
            AND C_CAMPAIGN = ''MW_BROWSE_PDP_W2_LOYALTY_OCT2017''
            AND C_SOURCE = ''EMAIL'' THEN ''Trigger''
            WHEN "Channel" = ''SMS''
            AND CONTAINS(C_SOURCE, ''ATTENTIVE'')
            AND CONTAINS(C_CAMPAIGN, ''SPRINGCOLLECTION'') THEN ''Marketing''
            WHEN "Channel" = ''SMS''
            AND CONTAINS(C_SOURCE, ''ATTENTIVE'')
            AND CONTAINS(C_CAMPAIGN, ''(NOT SET)'') THEN ''Marketing''
            WHEN "Channel" = ''SMS''
            AND CONTAINS(C_SOURCE, ''ATTENTIVE'')
            AND CONTAINS(C_CAMPAIGN, ''25OFF150'') THEN ''Promo''
            WHEN "Channel" = ''SMS''
            AND CONTAINS(C_SOURCE, ''ATTENTIVE'')
            AND CONTAINS(C_CAMPAIGN, ''25OFF150'') THEN ''Promo''
            WHEN "Channel" = ''SMS''
            AND CONTAINS(C_SOURCE, ''ATTENTIVE'')
            AND CONTAINS(C_CAMPAIGN, ''20220331_UPTO40OFF_LAUNCH'') THEN ''Promo''
            WHEN "Channel" = ''SMS''
            AND C_CAMPAIGN IN (
                ''MSMS00002-20220406_MW_WELCOME1'',
                ''MSMS00003-20220406_MW_WELCOME2'',
                ''MSMS00108-20221214_MW_LOYALTY_REWARDEXPIRING'',
                ''MSMS00124-20230104_MW_LOYALTY_BIRTHDAY'',
                ''MSMS00125-20230104_MW_LOYALTY_BIRTHDAYREMINDER'',
                ''MSMS00128-20230104_MW_LOYALTY_CLOSETOUPGRADE_STAR'',
                ''SMS-EGIFTCARD122321''
            ) THEN ''Trigger''
            WHEN "Channel" = ''SMS''
            AND REGEXP_LIKE(C_CAMPAIGN, ''MSMS00378-20230928_MW_W_OCTOBER1NA'')
            AND REGEXP_LIKE(C_SOURCE, ''^SFMC$'', ''i'') THEN ''Marketing''
            WHEN "Channel" = ''SMS''
            AND C_CAMPAIGN IN (
                ''MSMS00413-20231116_MW_W_BLACKFRIDAY40OFF'',
                ''MSMS00416-20231121_MW_W_BLACKFRIDAY_NEWSTYLESADDED'',
                ''MSMS00417-20231124_MW_W_BLACKFRIDAY_50OFF'',
                ''MSMS00419-20231126_MW_W_CYBERMONDAY''
            ) THEN ''Promo''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_CAMPAIGN, ''ADVANTAGEPLUS'') THEN ''Advantage Plus''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_CAMPAIGN, ''DABA'') THEN ''Dynamic''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_CAMPAIGN, ''DPA'') THEN ''Dynamic''
            WHEN C_CAMPAIGN IN (
                ''BR^US^WHENTHEFITHITS^AUG^AP^TRAFF^F^8.23.2022AP^AP^ENG_WCA_CRM^PPLA^DENIM^WOMENSBRANDCAMPAIGN_PAIDCAROUSELGRID''
            ) THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND C_CAMPAIGN IN (
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.09.2023^AP^AP^DEMO^PPLA^TOPS^BLACKFRIDAYPROMO_30OFF_GREENSWEATER'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.09.2023^AP^AP^DEMO^PPVA^MULTI^BLACKFRIDAYPROMO_30OFF_WANTLIST'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.16.2023^AP^AP^DEMO^PPLA^GRAPHIC^BLACKFRIDAYPROMO_40OFF_BERRIES'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.16.2023^AP^AP^DEMO^PPLA^TOPS^BLACKFRIDAYPROMO_40OFF_WHITESWEATER'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.23.2023^AP^AP^DEMO^PPLA^DENIM^BLACKFRIDAYPROMO_50OFF_DENIM'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.23.2023^AP^AP^DEMO^PPLA^GRAPHIC^BLACKFRIDAYPROMO_50OFF_BERRIES'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.23.2023^AP^AP^DEMO^PPLA^GRAPHIC^BLACKFRIDAYPROMO_50OFF_GRAPHIC'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.23.2023^AP^AP^DEMO^PPLA^MULTI^BLACKFRIDAYPROMO_50OFF_DUALGENDER'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.23.2023^AP^AP^DEMO^PPLA^PANTS^BLACKFRIDAYPROMO_50OFF_HARLOWPANT'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.23.2023^AP^AP^DEMO^PPLA^TOPS^BLACKFRIDAYPROMO_50OFF_WHITESWEATER'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.26.2023^AP^AP^DEMO^PPLA^DENIM^BLACKFRIDAYPROMO_CYBERMONDAY_DENIM'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^CONV^F^11.26.2023^AP^AP^DEMO^PPLA^GRAPHIC^BLACKFRIDAYPROMO_CYBERMONDAY_GRAPHIC'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^DPA^F^11.16.2023^AP^AP^DEMO^MPPA^BLACKFRIDAYPROMOCOPY_40OFF^NOCR'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^DPA^F^11.23.2023^AP^AP^DEMO^MPPA^BLACKFRIDAYPROMOCOPY_50OFF^NOCR'',
                ''PR^US^ADVANTAGEPLUS^NOV^AP^DPA^F^11.26.2023^AP^AP^DEMO^MPPA^BLACKFRIDAYPROMOCOPY_CYBERMONDAY^NOCR'',
                ''PR^US^ADVANTAGEPLUS^SEPT^AP^CONV^F^9.12.2023^AP^AP^DEMO^PPLA^DENIM^HARLOW_LOYALTYPROMO''
            ) THEN ''Promo''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''TIKTOK'')
            AND CONTAINS(C_CAMPAIGN, ''CREATOR'') THEN ''Creator''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''FACEBOOK'')
            AND CONTAINS(C_CAMPAIGN, ''PRODUCT_LDWPROMO'') THEN ''Promo''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''FACEBOOK'')
            AND CONTAINS(C_CAMPAIGN, ''PROMO_EXTRA30OFFSALE'') THEN ''Promo''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''^(?I)FACEBOOK$'')
            AND CONTAINS(C_CAMPAIGN, ''PRODUCT'') THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''PINTEREST'')
            AND CONTAINS(C_CAMPAIGN, ''PAID'') THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''PINTEREST'')
            AND CONTAINS(C_CAMPAIGN, ''PINTEREST'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''DHGALLERIES'')
            AND CONTAINS(C_CAMPAIGN, ''SITE'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''DASHHUDSON'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_SOURCE, ''IGSHOPPING'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_SOURCE, ''TIKTOK'')
            AND CONTAINS(C_CAMPAIGN, ''OBJECTIVETEST_'') THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_SOURCE, ''TIKTOK'')
            AND REGEXP_LIKE(C_INITIATIVE, ''CONTENT'') THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND C_SOURCE IN (''HOOBE'', ''XOMACENNA'') THEN ''Creator''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(
                C_CAMPAIGN,
                ''RT^US^PROMO_EXTRA30OFF^DEC^FAN_FB_IG^CONV^F^12_26_2020^DE_MO^EXIG_FEFB_FEIG_MPFB_NBIAN_STFB_STIG^CRM_WCA^PPLA^PROMO_EXTRA30OFF_2^12_26_BIGDEAL_30OFFSALE_PAIDINFEED_3_12_26_BIGDEAL''
            ) THEN ''Promo''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(
                C_CAMPAIGN,
                ''RT^US^PRODUCT^OCT^FAN_FB_IG^CONV^F^10_06_2020^DE_MO^EXIG_FEFB_FEIG_NBIAN^CRM_WCA^PPLA^NEWARRIVALS^OCTOBERCROPS14_RTED''
            ) THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_CAMPAIGN, ''OSMINST901'')
            OR CONTAINS(C_CAMPAIGN, ''MWPINT0247'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND C_CAMPAIGN IN (
                ''OSMINST-99105940549'',
                ''LIKESHOP'',
                ''LATER-LINKINBIO-CREATIVEGROWTH''
            ) THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(
                C_CAMPAIGN,
                ''RT-USNOVEMBERNEWARRIVALS10.24|NO|US|NF}|D|FB|PPLA|F|38|47|NOLIST|NOINT|NOBHV|CRMMWLOYAL''
            ) THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(
                C_CAMPAIGN,
                ''RT^US^PROMO_UPTO40OFF^APR^FAN_FB_IG^CONV^F^04_06_2021^DE_MO^EXIG_FEFB_FEIG_MPFB_NBIAN_STIG^CRM_WCA^PPLA^UPTO40OFF^04_06_UPTO40OFFPURCHASE_PAIDINFEED-6''
            ) THEN ''Promo''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_SOURCE, ''^DASH HUDSON$'', ''i'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND ENDSWITH(C_CAMPAIGN, ''-ORG'') THEN ''Organic''
            WHEN "Channel" = ''PAID SEARCH''
            AND STARTSWITH(C_CAMPAIGN, ''MW_BR_'') THEN ''Brand Search''
            WHEN "Channel" = ''PAID SEARCH''
            AND STARTSWITH(C_CAMPAIGN, ''MW_NB_'') THEN ''Non-Brand Search''
            WHEN "Channel" = ''PAID SEARCH''
            AND STARTSWITH(C_CAMPAIGN, ''MADEWELL_SHOPPING_PLA'') THEN ''Shopping Ads''
            WHEN "Channel" = ''PAID SEARCH''
            AND CONTAINS(C_CAMPAIGN, ''_PLA_'') THEN ''Shopping Ads''
            WHEN "Channel" = ''PAID SEARCH''
            AND C_SOURCE IN (''THESKIMM'')
            AND C_CAMPAIGN != ''MWAFFI00001'' THEN ''Other''
            WHEN "Channel" = ''PAID SEARCH''
            AND C_SOURCE IN (''THESKIMM'')
            AND C_CAMPAIGN != ''MWAFFI00001'' THEN ''Other''
            WHEN "Channel" = ''PAID SEARCH''
            AND C_SOURCE IN (''FACEBOOK'', ''TIKTOK'')
            AND C_CAMPAIGN = ''MWAFFI00001'' THEN ''Other''
            WHEN "Channel" = ''AFFILIATE''
            AND REGEXP_LIKE(C_INITIATIVE, ''^LOYALTY$'', ''i'') THEN ''Loyalty''
            WHEN "Channel" = ''AFFILIATE''
            AND REGEXP_LIKE(C_INITIATIVE, ''^COUPON$'', ''i'') THEN ''Coupon''
            WHEN "Channel" = ''AFFILIATE''
            AND (
                REGEXP_LIKE(C_INITIATIVE, ''^BLOGGERS$'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^BLOGGER$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^AMBASSADOR$'', ''i'')
            ) THEN ''Bloggers''
            WHEN "Channel" = ''AFFILIATE''
            AND (
                REGEXP_LIKE(C_INITIATIVE, ''^MEDIA$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SHOPPING & CONTENT$'', ''i'')
            ) THEN ''Media/Content''
            WHEN "Channel" = ''AFFILIATE''
            AND REGEXP_LIKE(C_INITIATIVE, ''^SHOPPING$'', ''i'')
            AND C_LASTTOUCHCHANNEL != ''PAID SEARCH'' THEN ''Media/Content''
            WHEN "Channel" = ''AFFILIATE''
            AND REGEXP_LIKE(C_INITIATIVE, ''^CONTENT$'', ''i'') THEN ''Media/Content''
            WHEN "Channel" = ''AFFILIATE''
            AND C_SOURCE IN (
                ''AFFILIATE'',
                ''DIGIDIP'',
                ''HOWL TECHNOLOGIES, INC.'',
                ''HOWL+TECHNOLOGIES,+INC.'',
                ''HUE & STRIPE'',
                ''JOANNA GODDARD, INC.'',
                ''JOANNA GODDARD, INC.'',
                ''KAT GRIFFIN'',
                ''MAGICLINKS'',
                ''RSTYLE.ME'',
                ''REWARDSTYLE'',
                ''SHOP MY SHELF, INC.'',
                ''SHOP+MY+SHELF,+INC.'',
                ''SHOPLOOK INC.'',
                ''SHOPLOOK''
            ) THEN ''Bloggers''
            WHEN "Channel" = ''AFFILIATE''
            AND C_SOURCE IN (
                ''A360 MEDIA, LLC'',
                ''ACTIVE JUNKY, INC.'',
                ''BRANDCYCLE INC.'',
                ''BRANDCYCLE+INC.'',
                ''BUSINESS INSIDER'',
                ''BUZZFEED'',
                ''BUZZFEED MEDIA ENTERPRISES, INC.'',
                ''BUZZFEED+MEDIA+ENTERPRISES,+INC.'',
                ''BYRDIE.COM'',
                ''CLIQUE MEDIA, INC. | WHO WHAT WEAR'',
                ''CLIQUE+MEDIA,+INC.++|+WHO+WHAT+WEAR'',
                ''CNN DIGITAL'',
                ''CONDÉ NAST'',
                ''CUPOFJO.COM'',
                ''DAPPERED'',
                ''DOW JONES & COMPANY, INC.'',
                ''E! NEWS'',
                ''E! NEWS'',
                ''E!+NEWS'',
                ''EFFORTLESSGENT'',
                ''EFFORTLESSGENT'',
                ''FOOD52, INC.'',
                ''FORBES MEDIA'',
                ''FORBES.COM'',
                ''FUTURE US, LLC | WHO WHAT WEAR'',
                ''FUTURE PUBLISHING LIMITED'',
                ''FUTURE PUBLISHING LTD'',
                ''FUTURE PUBLISHING LTD SAVINGS'',
                ''GLITTER MAGAZINE | SOEURS MEDIA GROUP'',
                ''GOODPIX (PIXAVO, INC)'',
                ''HEARST MAGAZINE MEDIA'',
                ''HEARST+MAGAZINE+MEDIA'',
                ''ID.ME'',
                ''INSTYLE.COM'',
                ''INSIDEHOOK'',
                ''LEAF GROUP'',
                ''LEAF+GROUP'',
                ''MAVELY'',
                ''MOTHERLY'',
                ''MEREDITH CORPORATION'',
                ''MODESENS INC.'',
                ''NEW YORK POST'',
                ''NEW+YORK+POST'',
                ''NYMAG.COM'',
                ''NBCUNIVERSAL (US)'',
                ''PAUL LARGE'',
                ''PAUL+LARGE'',
                ''PENSKE MEDIA CORPORATION'',
                ''POPSUGAR.COM'',
                ''REVIEWED.COM'',
                ''RMS PROJECTS LLC'',
                ''RMS PROJECTS LLC'',
                ''SITEPLUG'',
                ''SLEEK'',
                ''SKIMLINKS'',
                ''SOVRN INC'',
                ''THE ARENA PLATFORM, INC'',
                ''THE+ARENA+PLATFORM,+INC'',
                ''THE DAILY BEAST'',
                ''TINYBEANS USA LTD'',
                ''THESKIMM.COM'',
                ''THESKIMM'',
                ''WIRECUTTER INC.'',
                ''WIRECUTTER+INC.'',
                ''WILDFIRE SYSTEMS'',
                ''WHAT TO EXPECT'',
                ''WHOWHATWEAR.COM'',
                ''WOW MEDIA PRODUCTS INC.'',
                ''VOX MEDIA''
            ) THEN ''Media/Content''
            WHEN "Channel" = ''AFFILIATE''
            AND C_SOURCE IN (
                ''AFFIRM'',
                ''AFFIRM INC.'',
                ''AFTERPAY US INC'',
                ''AFTERPAY+US+INC,'',
                ''CC.RETAILMENOT.COM'',
                ''CHICHIHAHA LIMITED'',
                ''DEMAND.IO'',
                ''DEALMOON.COM'',
                ''FATCOUPON TECHNOLOGY LTD'',
                ''FATCOUPON+TECHNOLOGY+LTD'',
                ''FORBES COUPONS (UPFEAT MEDIA)'',
                ''GSG NORTH AMERICA LLC'',
                ''JOINHONEY.COM'',
                ''KARMA (FORMERLY SHOPTAGR)'',
                ''KARMA SHOPPING LTD'',
                ''KARMA+SHOPPING+LTD'',
                ''KLARNA INC. (U.S.)'',
                ''KLARNA+INC.+(U.S.)'',
                ''LINKGAINS (HK) LIMITED'',
                ''PRICEPP LLC'',
                ''REBATESME LLC'',
                ''RETAILMENOT.COM'',
                ''SAVINGS UNITED USA'',
                ''SLICKDEALS LLC'',
                ''SMTM'',
                ''WHALESHARK MEDIA: RETAILMENOT.COM'',
                ''ZIP CO US (PREVIOUSLY QUADPAY)''
            ) THEN ''Coupon''
            WHEN "Channel" = ''AFFILIATE''
            AND C_SOURCE IN (
                ''BEFRUGAL.COM'',
                ''CAPITAL ONE SHOPPING'',
                ''CARTERA COMMERCE'',
                ''CARTERA+COMMERCE'',
                ''CASHREWARDS OPERATIONS PTY LTD'',
                ''COUPONCABIN'',
                ''EXTRABUX, INC.'',
                ''FLEXOFFERS.COM, LLC'',
                ''HAITAO LLC'',
                ''HONEY SCIENCE CORPORATION'',
                ''IBOTTA, INC.'',
                ''INCENTIVE NETWORKS'',
                ''PIGGY, LLC'',
                ''PRODEGE, LLC'',
                ''RAKUTEN.COM'',
                ''TOPCASHBACK LTD'',
                ''TOPCASHBACK (USA) INC''
            ) THEN ''Loyalty''
            WHEN "Channel" = ''AFFILIATE''
            AND CONTAINS(C_SOURCE, ''SHOPSTYLE'') THEN ''Bloggers''
            WHEN "Channel" = ''AFFILIATE''
            AND CONTAINS(C_SOURCE, ''EBATES'') THEN ''Loyalty''
            WHEN "Channel" = ''AFFILIATE''
            AND REGEXP_LIKE(C_SOURCE, ''LTK'')
            AND REGEXP_LIKE(C_SOURCE, ''AFFILIATE'') THEN ''Bloggers''
            WHEN "Channel" = ''AFFILIATE''
            AND REGEXP_LIKE(C_SOURCE, ''^RSTYLE.ME$'', ''i'') THEN ''Bloggers''
            WHEN "Channel" = ''AFFILIATE''
            AND REGEXP_LIKE(C_SOURCE, ''^SHOPSTYLE'', ''i'') THEN ''Bloggers''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^SALE$'', ''i'') THEN ''Promo''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^PROMO$'', ''i'') THEN ''Promo''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^MIX$'', ''i'') THEN ''Mix''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^TRIGGER$'', ''i'') THEN ''Trigger''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^TRANSACTIONAL$'', ''i'') THEN ''Transactional''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^TRANSACTION$'', ''i'') THEN ''Transactional''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^BAU$'', ''i'') THEN ''Bau''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^MARKETING$'', ''i'') THEN ''Marketing''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^BRANDING$'', ''i'')
            AND C_SOURCE != ''FACEBOOK''
            AND C_SOURCE != ''PINTEREST'' THEN ''Branding''
            WHEN "Channel" = ''EMAIL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^BRANDING$'', ''i'')
            AND C_SOURCE != ''FACEBOOK''
            AND C_SOURCE != ''PINTEREST'' THEN ''Branding''
            WHEN "Channel" = ''EMAIL'' THEN ''Other''
            WHEN "Channel" = ''SMS''
            AND REGEXP_LIKE(C_INITIATIVE, ''^PROMO$'', ''i'') THEN ''Promo''
            WHEN "Channel" = ''SMS''
            AND REGEXP_LIKE(C_INITIATIVE, ''^MARKETING$'', ''i'') THEN ''Marketing''
            WHEN "Channel" = ''SMS''
            AND REGEXP_LIKE(C_INITIATIVE, ''^BRANDING$'', ''i'') THEN ''Branding''
            WHEN "Channel" = ''SMS''
            AND REGEXP_LIKE(C_INITIATIVE, ''^TRIGGER$'', ''i'') THEN ''Trigger''
            WHEN "Channel" = ''SMS'' THEN ''Other''
            WHEN "Channel" = ''PAID SEARCH''
            AND (
                REGEXP_LIKE(C_INITIATIVE, ''^BRAND_SEARCH$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SEARCH BRAND$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SEARCH_BRAND$'', ''i'')
                OR STARTSWITH(C_INITIATIVE, ''MW_BR_'')
            ) THEN ''Brand Search''
            WHEN "Channel" = ''PAID SEARCH''
            AND (
                REGEXP_LIKE(C_INITIATIVE, ''^NONBRAND_SEARCH$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SEARCH NONBRAND$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SEARCH_NONBRAND$'', ''i'')
            ) THEN ''Non-Brand Search''
            WHEN "Channel" = ''PAID SEARCH''
            AND REGEXP_LIKE(C_INITIATIVE, ''^SHOPPING_ADS$'', ''i'')
            AND C_SOURCE != ''FACEBOOK'' THEN ''Shopping Ads''
            WHEN "Channel" = ''PAID SEARCH''
            AND (
                REGEXP_LIKE(C_INITIATIVE, ''^SHOPPING ADS NONBRAND$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SHOPPING_NONBRAND_SSC$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SHOPPING_NONBRAND_SSC_MEN$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SMART SHOPPING$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SMART_SHOPPING$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SHOPPING_NONBRAND_SSC_NCA$'', ''i'')
                OR REGEXP_LIKE(C_INITIATIVE, ''^SHOPPING ADS BRAND$'', ''i'')
                OR CONTAINS(C_INITIATIVE, ''_PLA_'')
            ) THEN ''Shopping Ads''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^DYNAMIC$'', ''i'') THEN ''Dynamic''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^PROMO$'', ''i'') THEN ''Promo''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^PRODUCT$'', ''i'') THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_INITIATIVE, ''ADVANTAGEPLUS'') THEN ''Advantage Plus''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_INITIATIVE, ''ASC'') THEN ''Advantage Plus''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^ORGANIC$'', ''i'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^SOCIALORGANIC$'', ''i'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^PARTNERSHIP$'', ''i'') THEN ''Creator''
            WHEN "Channel" = ''SOCIAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^CREATOR$'', ''i'') THEN ''Creator''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_INITIATIVE, ''DPA'') THEN ''Dynamic''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_INITIATIVE, ''PRODUCT'') THEN ''Product''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_INITIATIVE, ''WWW.INSTAGRAM.COM'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL''
            AND CONTAINS(C_INITIATIVE, ''DASHHUDSON'') THEN ''Organic''
            WHEN "Channel" = ''SOCIAL'' THEN ''Other''
            WHEN "Channel" = ''REFERRAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^FORGOT_PASSWORD$'', ''i'') THEN ''Forgot Password''
            WHEN "Channel" = ''REFERRAL''
            AND C_CAMPAIGN = ''2024_JC_WEBAPPPASSWORDLESSLOGIN_US_EMSL'' THEN ''Forgot Password''
            WHEN "Channel" = ''REFERRAL''
            AND REGEXP_LIKE(C_CAMPAIGN, ''^PASSWORD-RESET-EMAIL$'', ''i'') THEN ''Forgot Password''
            WHEN "Channel" = ''REFERRAL''
            AND REGEXP_LIKE(C_CAMPAIGN, ''^CHROME-CART$'', ''i'') THEN ''Other''
            WHEN "Channel" = ''REFERRAL''
            AND CONTAINS(C_SOURCE, ''TALKABLE'') THEN ''Vendor''
            WHEN "Channel" = ''REFERRAL''
            AND REGEXP_LIKE(C_INITIATIVE, ''^VENDOR$'', ''i'') THEN ''Vendor''
            WHEN "Channel" = ''REFERRAL''
            AND REGEXP_LIKE(LOWER(C_INITIATIVE), ''TRANSACTIONAL'') THEN ''Forgot Password''
            WHEN "Channel" = ''REFERRAL''
            AND C_SOURCE IN (''PORTAL.AFTERPAY.COM'', ''APPLEID.APPLE.COM'') THEN ''Alt Payment Methods''
            WHEN "Channel" = ''REFERRAL''
            AND C_INITIATIVE IN (''SHIPPINGTRACKING'', ''SHIPPINGRETURN'') THEN ''Shipping & Returns''
            WHEN "Channel" = ''REFERRAL''
            AND C_CAMPAIGN = ''(NOT SET)''
            AND C_SOURCE = ''REFERRAL'' THEN ''Other''
            WHEN "Channel" = ''REFERRAL'' THEN ''Other''
            ELSE ''Other''
        END AS "Initiative",
        coalesce(C_INITIATIVE, '''') AS "Source Initiative",
        coalesce(C_CAMPAIGN, '''') AS C_CAMPAIGN,
        CASE
            CSU."Loyalty Tier"
            WHEN ''Insider'' THEN 1
            WHEN ''Star'' THEN 2
            WHEN ''Icon'' THEN 3
            WHEN ''Icon+'' THEN 4
            ELSE 5
        END AS "Loyalty Tier Week",
        CASE
            CSU."Loyalty Tier Month"
            WHEN ''Insider'' THEN 1
            WHEN ''Star'' THEN 2
            WHEN ''Icon'' THEN 3
            WHEN ''Icon+'' THEN 4
            ELSE 5
        END AS "Loyalty Tier Month",
        CASE
            CSU."Loyalty Tier Quarter"
            WHEN ''Insider'' THEN 1
            WHEN ''Star'' THEN 2
            WHEN ''Icon'' THEN 3
            WHEN ''Icon+'' THEN 4
            ELSE 5
        END AS "Loyalty Tier Quarter",
        CASE
            CSU."Loyalty Tier Year"
            WHEN ''Insider'' THEN 1
            WHEN ''Star'' THEN 2
            WHEN ''Icon'' THEN 3
            WHEN ''Icon+'' THEN 4
            ELSE 5
        END AS "Loyalty Tier Year",
        CASE
            CSU."Loyalty Tier Year LY"
            WHEN ''Insider'' THEN 1
            WHEN ''Star'' THEN 2
            WHEN ''Icon'' THEN 3
            WHEN ''Icon+'' THEN 4
            ELSE 5
        END AS "Loyalty Tier LY Same",
        CASE
            CSU."LW Loyalty Tier"
            WHEN ''Insider'' THEN 1
            WHEN ''Star'' THEN 2
            WHEN ''Icon'' THEN 3
            WHEN ''Icon+'' THEN 4
            ELSE 5
        END AS "LW Loyalty Tier",
        case
            when R.Order_ID is null then ''No Reward''
            else ''Reward''
        END as "Reward Flag",
        case
            when c.c_employeeflag = ''Y''
            and (
                date(c_employeestartdate) <= date(ts.transactiondate)
                AND (
                    c_employeeenddate is null
                    OR date(c_employeeenddate) >= date(ts.transactiondate)
                )
            ) then 1
            else 0
        end as "Employee Status at Transaction",
        case
            when C.buyeridentification = ''Identified'' then 1
            else 0
        end as buyer_flag,
        TO_NUMBER(TO_CHAR(C.c_loyaltysignupdate, ''YYYYMMDD'')) AS loyaltysignupdate,
        TS.C_Loyaltyflag,
        case
            when email = ''Unknown'' then ''N''
            else ''Y''
        end as "Email Capture Flag",
        case
            C.c_loyaltysignupchannel
            when ''ECOMM'' then 1
            when ''POS'' then 2
            else null
        end as "Loyalty Signup Channel",
        case
            os.type
            when ''Digital'' then 1
            when ''Physical'' then 2
            else null
        end as "Channel Flag",
        ABS(
            TO_NUMBER(
                HASH(
                    ''MW'' || ''|'' || IFNULL(TO_VARCHAR(C_STATUSTYPE), '''') || ''|''
                )
            )
        ) AS "HASHKEY_StatusType MW",
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL(
                        "Hash Key - Payment",
                        ''''
                    )
                )
            )
        ) AS "Hash Key - Payment",
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL(
                        coalesce(l2.zip, case when os.type = ''Physical'' then os.zip end),
                        ''''
                    )
                )
            )
        ) as "Hash Key - Geography"
    FROM
        CDP.PUBLIC.TransactionSummary TS
        JOIN promo_code PCD ON TS.SOURCETRANSACTIONITEMNUMBER = PCD.SOURCETRANSACTIONITEMNUMBER
        JOIN rpt.mastercustomer_ids ids ON TS.MASTERCUSTOMERID = ids.MASTERCUSTOMERID
        AND ids."Source" = 1
        LEFT JOIN payment_info pay on pay.transactionid = TS.transactionid
        LEFT JOIN CDP.PUBLIC.PRODUCTSUMMARY AS c_productsummary on TS.PRODUCTID = c_productsummary.ID
        LEFT JOIN CDP.PUBLIC.PRODUCTCATEGORYXREF AS c_productcategoryxref ON c_productsummary.ID = c_productcategoryxref.PRODUCTID
        LEFT JOIN CDP.PUBLIC.PRODUCTCATEGORYSUMMARY AS c_productcategorysummary ON c_productcategoryxref.PRODUCTCATEGORYID = c_productcategorysummary.ID
        LEFT JOIN CTE_Rewards R ON R.Order_ID = TS.TRANSACTIONID
        LEFT JOIN customersummary C ON TS.MASTERCUSTOMERID = C.MASTERCUSTOMERID
        LEFT JOIN CDP.PUBLIC.ORGANIZATIONSUMMARY OS ON TS.ORGANIZATIONID = OS.ID
        LEFT JOIN CDP.PUBLIC.TIMESUMMARY TT ON DATE(TS.TRANSACTIONDATE) = DATE(TT.DATEINUNIX)
        LEFT JOIN CDP.PUBLIC.TIMESUMMARY TL ON DATE(C.C_LOYALTYSIGNUPDATE) = DATE(TL.DATEINUNIX)
        LEFT JOIN RPT."MADEWELL LOYALTY TIER" CSU ON TS.MASTERCUSTOMERID = CSU."MasterCustomer ID"
        AND TT.ID = CSU."Date Key"
        AND CSU."MasterCustomer Transaction Sequence" = TS.MASTERCUSTOMERTRANSACTIONSEQUENCE
        left join cdp.public.address a2 on TS.c_billingaddress = a2.sourceaddressnumber
        left join ds_dev.joan.zip_dma_cell l2 on (
            case
                when a2.country = ''US'' then a2.zip
                else null
            end
        ) = l2.zip
    WHERE
        TT.FISCALYEAR >= 2024
    GROUP BY
        ALL
),
cte2 as (
    SELECT
        NULL AS SOURCETRANSACTIONITEMNUMBER,
        NULL AS "Promo Code",
        NULL AS "Loyalty Key",
        NULL AS "Transaction Date",
        NULL AS "Organization ID",
        NULL AS "Product ID",
        NULL AS "Transaction ID",
        NULL AS "Price Type",
        ids."Customer Id" AS "Master Customer Key",
        NULL AS "Sale Revenue",
        NULL AS "Other Revenue",
        NULL AS "Discount",
        NULL AS "Other Cost",
        NULL AS "Shipping Cost",
        NULL AS "Quantity",
        NULL AS "Cost Basis",
        NULL AS "Loyalty Points Redeemed",
        NULL AS "Loyalty Points Earned",
        NULL AS "Shipping Revenue",
        NULL AS "Promo Sale Revenue",
        NULL AS "Promo Other Revenue",
        NULL AS "Promo Discount",
        NULL AS "Promo Other Cost",
        NULL AS "Promo Shipping Cost",
        NULL AS "Promo Quantity",
        NULL AS "Promo Cost Basis",
        NULL AS "Promo Loyalty Points Redeemed",
        NULL AS "Promo Loyalty Points Earned",
        NULL AS "Hash Key - Status Type",
        NULL AS "Hash Key - Loyalty",
        NULL AS "Hash Key - Transaction Attributes",
        NULL AS "Source",
        NULL AS "Channel",
        NULL AS "Channel Type",
        NULL AS "Channel Sub Type",
        NULL AS "Initiative",
        NULL AS "Source Initiative",
        NULL AS C_CAMPAIGN,
        NULL AS "Loyalty Tier Week",
        NULL AS "Loyalty Tier Month",
        NULL AS "Loyalty Tier Quarter",
        NULL AS "Loyalty Tier Year",
        NULL AS "Loyalty Tier LY Same",
        NULL AS "Reward Flag",
        NULL AS "Employee Status at Transaction",
        0 as buyer_flag,
        TO_NUMBER(TO_CHAR(C.c_loyaltysignupdate, ''YYYYMMDD'')) AS loyaltysignupdate,
        NULL AS C_Loyaltyflag,
        case
            when email = ''Unknown'' then ''N''
            else ''Y''
        end as "Email Capture Flag",
        case
            C.c_loyaltysignupchannel
            when ''ECOMM'' then 1
            when ''POS'' then 2
            else null
        end as "Loyalty Signup Channel",
        null as "Channel Flag",
        NULL AS "HASHKEY_StatusType MW",
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL
                    (
                        null,
                        ''''
                    )
                )
            )
        ) AS "Hash Key - Payment",
        ABS(
            TO_NUMBER(
                HASH(
                    IFNULL(
                        null,
                        ''''
                    )
                )
            )
        ) as "Hash Key - Geography"
    FROM
        customersummary C
        JOIN rpt.mastercustomer_ids ids ON C.MASTERCUSTOMERID = ids.MASTERCUSTOMERID
        AND ids."Source" = 1
        JOIN CDP.PUBLIC.TIMESUMMARY TL ON DATE(C.C_LOYALTYSIGNUPDATE) = DATE(TL.DATEINUNIX)
        AND TL.FISCALYEAR >= 2024
    WHERE
        NOT EXISTS (
            SELECT
                1
            FROM
                CDP.PUBLIC.TRANSACTIONSUMMARY ts
                join CDP.PUBLIC.TIMESUMMARY tl on date(ts.transactiontimestamp) = date(tl.dateinunix)
                AND FISCALYEAR >= 2024
            WHERE
                TS.MASTERCUSTOMERID = C.MASTERCUSTOMERID
        )
    GROUP BY
        ALL
)
SELECT
    DISTINCT SOURCETRANSACTIONITEMNUMBER,
    DP.ID AS "Promo Id",
    "Loyalty Key",
    "Transaction Date",
    "Organization ID",
    "Product ID",
    "Transaction ID",
    "Price Type",
    T."Master Customer Key",
    "Sale Revenue",
    "Other Revenue",
    "Discount",
    "Other Cost",
    "Shipping Cost",
    "Quantity",
    "Cost Basis",
    "Loyalty Points Redeemed",
    "Loyalty Points Earned",
    "Shipping Revenue",
    "Promo Sale Revenue",
    "Promo Other Revenue",
    "Promo Discount",
    "Promo Other Cost",
    "Promo Shipping Cost",
    "Promo Quantity",
    "Promo Cost Basis",
    "Promo Loyalty Points Redeemed",
    "Promo Loyalty Points Earned",
    "Hash Key - Status Type",
    "Hash Key - Loyalty",
    "Hash Key - Transaction Attributes",
    IFNULL(GA.ID, 0) AS "Channel Key",
    ABS(
        TO_NUMBER(
            HASH(
                IFNULL(TO_VARCHAR("Loyalty Tier Week"), '''') || ''|'' || IFNULL(TO_VARCHAR("Loyalty Tier Month"), '''') || ''|'' || IFNULL(TO_VARCHAR("Loyalty Tier Quarter"), '''') || ''|'' || IFNULL(TO_VARCHAR("Loyalty Tier Year"), '''') || ''|'' || IFNULL(TO_VARCHAR("Loyalty Tier LY Same"), '''') || ''|'' || IFNULL(TO_VARCHAR("LW Loyalty Tier"), '''') || ''|''
            )
        )
    ) AS "Hash Key - Loyalty Tier",
    "Reward Flag",
    "Employee Status at Transaction",
    buyer_flag,
    loyaltysignupdate,
    min_loyalty_signup_date,
    max_loyalty_signup_date,
    MAX(
        CASE
            WHEN C_Loyaltyflag is null then 0
            else 1
        end
    ) OVER (PARTITION BY "Transaction ID") as C_Loyaltyflag,
    "Email Capture Flag",
    "Loyalty Signup Channel",
    "Channel Flag",
    "HASHKEY_StatusType MW",
    "Hash Key - Payment",
    "Hash Key - Geography"
FROM
    CTE T
    LEFT JOIN RPT."GA CHANNEL" GA ON GA."Source" = T."Source"
    AND GA."Channel" = T."Channel"
    AND GA."Channel Type" = T."Channel Type"
    AND GA."Channel Sub Type" = T."Channel Sub Type"
    AND GA."Initiative" = T."Initiative"
    AND GA."Source Initiative" = T."Source Initiative"
    AND GA.C_CAMPAIGN = T.C_CAMPAIGN
    LEFT JOIN RPT."DIM PROMO" DP ON DP.MESSAGEID = T."Promo Code"
    LEFT JOIN CUSTOM M ON M."Master Customer Key" = T."Master Customer Key"
UNION ALL
SELECT
    DISTINCT SOURCETRANSACTIONITEMNUMBER,
    0 AS "Promo Id",
    "Loyalty Key",
    "Transaction Date",
    "Organization ID",
    "Product ID",
    "Transaction ID",
    "Price Type",
    "Master Customer Key",
    "Sale Revenue",
    "Other Revenue",
    "Discount",
    "Other Cost",
    "Shipping Cost",
    "Quantity",
    "Cost Basis",
    "Loyalty Points Redeemed",
    "Loyalty Points Earned",
    "Shipping Revenue",
    "Promo Sale Revenue",
    "Promo Other Revenue",
    "Promo Discount",
    "Promo Other Cost",
    "Promo Shipping Cost",
    "Promo Quantity",
    "Promo Cost Basis",
    "Promo Loyalty Points Redeemed",
    "Promo Loyalty Points Earned",
    "Hash Key - Status Type",
    "Hash Key - Loyalty",
    "Hash Key - Transaction Attributes",
    0 AS "Channel Key",
    NULL AS "Hash Key - Loyalty Tier",
    "Reward Flag",
    "Employee Status at Transaction",
    BUYER_FLAG as buyer_flag,
    loyaltysignupdate,
    null as min_loyalty_signup_date,
    null as max_loyalty_signup_date,
    C_Loyaltyflag,
    "Email Capture Flag",
    "Loyalty Signup Channel",
    "Channel Flag",
    "HASHKEY_StatusType MW",
    "Hash Key - Payment",
    "Hash Key - Geography"
FROM
    CTE2 T;
RETURN ''Tables RPT."Adhoc_Transaction_MW" and RPT."Transaction - Status_Type MW" created successfully.'';
END;
';
-- Dev copy of RPT."Adhoc Customer", taken from the DEPLOYED USP_POPULATE_ADHOC_CUSTOMER (EDW_MARKETING_PRD.XFRM).
-- Logic is the procedure's CREATE TABLE statement unchanged; only the target table is renamed.
-- All sources stay on the prod tables. Output: EDW_MARKETING.TEST."Adhoc Customer"

USE ROLE EDW_MARKETING_READ_WRITE_ROLE;
USE WAREHOUSE MARKETING_DEV_XS_WH;
USE DATABASE EDW_MARKETING;
USE SCHEMA TEST;

    CREATE OR REPLACE TABLE EDW_MARKETING.TEST."Adhoc Customer" AS
    WITH SFMC_OPT_IN AS (
        SELECT DISTINCT
            mc.mastercustomerid,
            MAX(CASE WHEN jc_optin_c = true AND jc_optin_update_date_c IS NOT NULL THEN 'Yes' ELSE 'No' END) AS SFMC_JC_OPT_IN,
            MAX(CASE WHEN fa_optin_c = true AND fa_optin_update_date_c IS NOT NULL THEN 'Yes' ELSE 'No' END) AS SFMC_FA_OPT_IN
        FROM salesforce.sfc_core.contact c
        LEFT JOIN cdp_jc.public.mastercustomer mc ON mc.customerid = c.id
        WHERE ((c.jc_optin_c = true AND c.jc_optin_update_date_c IS NOT NULL) OR (c.fa_optin_c = true AND c.fa_optin_update_date_c IS NOT NULL))
        GROUP BY ALL
    ),
    demographic AS (
        select
            distinct
            mastercustomerid as c_mastercustomerid,
            case gender
                when 'M' Then 'Male'
                when 'F' Then 'Female'
                else 'Missing' end as "Gender",
            CASE
                WHEN month(current_date()) < RIGHT(dob, 2)::numeric
                    THEN year(current_date()) - LEFT(dob, 4)::numeric - 1
                ELSE year(current_date()) - LEFT(dob, 4)::numeric
            END AS "Age",
            left(dob,4)::numeric as birth_year,
            case
                when birth_year <= 1964 then 'Boomers'
                when birth_year >= 1965 and birth_year <= 1980 then 'Gen X'
                when birth_year >= 1981 and birth_year <= 1996 then 'Millennials'
                when birth_year >= 1997 and birth_year <= 2011 then 'Gen Z'
                when birth_year >= 2012 and birth_year <= year(current_date()) then 'Gen Alpha'
                else 'Missing'
            end as "Age Generations",
            "HHI" as "HHI",
            CASE 
                WHEN "HHI" < 100000 THEN '< $100K'
                WHEN "HHI" >= 100000 AND "HHI" < 250000 THEN '$100K' || CHR(8211) || '$249K'
                WHEN "HHI" >= 250000 THEN '$250K+'
                ELSE 'Missing'
            END AS "HHI Buckets",
            CASE 
                WHEN "HHI" < 100000 THEN 1
                WHEN "HHI" >= 100000 AND "HHI" < 250000 THEN 2
                WHEN "HHI" >= 250000 THEN 3
                ELSE 4
            END AS "HHI Buckets Sort",
            case marital_status
                when 'W' then 'Widowed'
                when 'M' then 'Married'
                when 'S' then 'Single'
                when 'D' then 'Divorced'
                else 'Missing' end as "Marital Status",
            case "Gender" when 'Female' then 1 when 'Male' then 2 when 'Missing' then 3 end as gender_sort,
            case "Age Generations"
                when 'Gen Alpha' then 1 
                when 'Gen Z' then 2
                when 'Millennials' then 3
                when 'Gen X' then 4
                when 'Boomers' then 5
                when 'Missing' then 6
            end as age_generation_sort
        FROM ds.public.jcfa_tu_demos
    ),
    FilteredData AS (
        select
            distinct external_customer_id,
            case
                when brand in ('FA', 'fa', 'factory') then 'FA'
                when brand in ('JC', 'jc', 'jcrew') then 'JC'
                else NULL
            end as brand,
        from
            loyalty.jc_prd.prd_jc_customers
        where
            status = 'active'
            and channel <> 'online'
            and loyalty_customer_id not in (
                select
                    loyalty_customer_id
                from
                    loyalty.jc_prd.prd_jc_delete
                UNION
                select
                    victim_loyalty_customer_id
                from
                    loyalty.jc_prd.prd_jc_merge
            ) qualify max(date(record_created_date)) over (partition by external_customer_id) = date(record_created_date)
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
    loyalty_signups as (
        select
            distinct l.* exclude brand,
            cal.fiscalyear,
            cal.fiscalweek,
            date(l.enrolled_at),
            mc.mastercustomerid,
            case
                when l.brand in ('FA', 'fa', 'factory') then 'FA'
                when l.brand in ('JC', 'jc', 'jcrew') then 'JC'
                else null
            end as brand
        from
            (
                select
                    *
                from
                    loyalty.jc_prd.prd_jc_customers
                where
                    status = 'active'
                    and loyalty_customer_id not in (
                        select
                            loyalty_customer_id
                        from
                            loyalty.jc_prd.prd_jc_delete
                        UNION
                        select
                            victim_loyalty_customer_id
                        from
                            loyalty.jc_prd.prd_jc_merge
                    ) qualify max(date(record_created_date)) over (partition by external_customer_id) = date(record_created_date)
            ) as l
            left join cdp_jc.public.customer as c on c.c_loyaltyid = l.external_customer_id
            left join cdp_jc.public.mastercustomer as mc on mc.customerid = c.id
            left join cdp_jc.public.timesummary as cal on date(cal.dateinunix) = date(l.enrolled_at)
        where
            (
                cal.fiscalyear >= 2024
                and date(cal.dateinunix) <= (
                    select
                        last_completed_fw_end
                    from
                        last_fw_end_date
                )
            )
            and l.channel = 'online'
    ),
    jc_welcome_bounces as (
        select
            distinct emailaddress,
            'Y' as jc_welcome_bounce_flag
        from
            cdp_prod.raw.jc_bounces
        where
            sendid in (
                select
                    distinct sendid
                from
                    cdp_prod.raw.jc_sendjobs
                where
                    emailname in (
                        'JC_Welcome_Series_day_2_non purchasers',
                        'JC_Welcome_Series_day_2_purchasers',
                        'JC_Welcome_Series_day_25_non_clickers',
                        'JC_Welcome_Series_Day3_M',
                        'JC_Welcome_Series_Day3_W',
                        'Welcome_JC_W1_Call_Center',
                        'Welcome_JC_W1_Footer',
                        'Welcome_JC_W1_JCR_Popup',
                        'Welcome_JC_W1_Store',
                        'FY25_Footer_JC_Welcome_Series_T3',
                        'FY25_JCP_Welcome_Series_T2_15Off_NonPurchaser',
                        'FY25_Footer_JC_Welcome_Series_T4_TopRated',
                        'FY25_JCP_Welcome_Series_T3_Purchaser',
                        'FY25_JCP_Welcome_Series_T3_15Off_NonPurchaser',
                        'FY25_JCP_Welcome_Series_T4_15Off_TopRated_NonPurchaser',
                        'FY25_Store_JCP_Welcome_Series_T1',
                        'FY25_Footer_JC_Welcome_Series_T1',
                        'FY25_Footer_JC_Welcome_Series_T2',
                        'FY25_JCP_Welcome_Series_T1_15Off',
                        'FY25_Store_JCP_Welcome_Series_T3',
                        'FY25_Footer_JC_Welcome_Series_T3',
                        'FY25_Store_JCP_Welcome_Series_T4_TopRated',
                        'FY25_JCP_Welcome_Series_T2_Purchaser'
                    )
            )
    ),
    fa_welcome_bounces as (
        select
            distinct emailaddress,
            'Y' as fa_welcome_bounce_flag
        from
            cdp_prod.raw.fa_bounces
        where
            sendid in (
                select
                    distinct sendid
                from
                    cdp_prod.raw.fa_sendjobs
                where
                    emailname in (
                        '20230821_FA_Welcome_Collegiate',
                        'FA_Welcome_BC_Lightbox_B_Touch1',
                        'FA_Welcome_BC_Lightbox_Touch2',
                        'FA_Welcome_BC_Lightbox_Touch3',
                        'FA_Welcome_BC_Lightbox_Touch4',
                        'FA_Welcome_Loyalty_Touch1_Lot5',
                        'FA_Welcome_Online_Footer_Touch1',
                        'FA_Welcome_Online_Footer_Touch2',
                        'FA_Welcome_Online_Footer_Touch3',
                        'FA_Welcome_Online_Footer_Touch4',
                        'FA_Welcome_Store_Touch1 - Lot 9',
                        'FA_Welcome_Store_Touch1 - Lot 9_202402',
                        'FA_Welcome_Store_Touch2_Lot8',
                        'FA_Welcome_Store_Touch2_Lot8_202402',
                        'FA_Welcome_Store_Touch3 Lot 10',
                        'FA_Welcome_Store_Touch3_Lot_10_202402',
                        'FA_Welcome_Store_Touch3_Lot9',
                        'FA_Welcome_Store_Touch4_202402',
                        '20230821_FA_Welcome_Collegiate',
                        'FA_Welcome_BC_Lightbox_B_Touch1',
                        'FA_Welcome_BC_Lightbox_Touch1',
                        'FA_Welcome_BC_Lightbox_Touch2',
                        'FA_Welcome_BC_Lightbox_Touch4',
                        'FA_Welcome_Loyalty_Touch1_Lot5',
                        'FA_Welcome_Online_Footer_Touch1',
                        'FA_Welcome_Online_Footer_Touch2',
                        'FA_Welcome_Online_Footer_Touch3',
                        'FA_Welcome_Online_Footer_Touch4',
                        'FA_Welcome_Store_Touch1 - Lot 9_202402',
                        'FA_Welcome_Store_Touch2_Lot8_202402',
                        'FA_Welcome_Store_Touch3_Lot_10_202402',
                        'FA_Welcome_Store_Touch4_202402',
                        'FA_Welcome_BC_Lightbox_Touch1',
                        'FA_Welcome_BC_Lightbox_Touch2',
                        'FA_Welcome_BC_Lightbox_Touch3',
                        'FA_Welcome_BC_Lightbox_Touch4',
                        'FA_Welcome_Loyalty_Touch1_Lot5',
                        'FA_Welcome_Online_Footer_Touch1',
                        'FA_Welcome_Online_Footer_Touch2',
                        'FA_Welcome_Online_Footer_Touch3',
                        'FA_Welcome_Online_Footer_Touch4',
                        'FA_Welcome_Store_Touch1 - Lot 9_202402',
                        'FA_Welcome_Store_Touch2_Lot8_202402',
                        'FA_Welcome_Store_Touch3_Lot_10_202402',
                        'FA_Welcome_Store_Touch4_202402'
                    )
            )
    ),
    enrollments as (
        select
            distinct l.*,
            case
                when l.brand = 'JC'
                and jb.jc_welcome_bounce_flag = 'Y' then 'Y'
                when l.brand = 'FA'
                and fb.fa_welcome_bounce_flag = 'Y' then 'Y'
                else 'N'
            end as welcome_bounce_flag,
            CASE
                WHEN brand = 'JC' THEN 1
                ELSE 0
            END AS IsJCrew,
            CASE
                WHEN brand = 'FA' THEN 1
                ELSE 0
            END AS IsFactory
        from
            loyalty_signups as l
            left join jc_welcome_bounces as jb on UPPER(jb.emailaddress) = UPPER(l.email)
            left join fa_welcome_bounces as fb on UPPER(fb.emailaddress) = UPPER(l.email)
        order by
            l.mastercustomerid,
            l.external_customer_id
    ),
    remove_duplicates as (
        select
            *
        from
            enrollments qualify row_number() over(
                partition by mastercustomerid
                order by
                    enrolled_at desc
            ) = 1
    ),
    final_enrolled as (
        select
            mastercustomerid,
            external_customer_id,
            enrolled_at,
            brand,
            case
                when welcome_bounce_flag = 'N' then 'N'
                else 'Y'
            end as bot_enrolled_flag,
            IsJCrew,
            IsFactory
        from
            remove_duplicates
    ),
    bot_enrollment_week as (
        select
            distinct brand,
            fiscalyear,
            fiscalweek
        from
            enrollments
        group by
            1,
            2,
            3
        having
            count(
                distinct case
                    when welcome_bounce_flag = 'N' then external_customer_id
                    else NULL
                end
            )::float / nullif(count(distinct external_customer_id), 0) < 0.8
    ),
    mapbrand AS (
        SELECT
            external_customer_id,
            MAX(
                CASE
                    WHEN LOWER(TRIM("BRAND")) IN ('jc', 'jcrew') THEN 1
                    ELSE 0
                END
            ) AS IsJCrew,
            MAX(
                CASE
                    WHEN LOWER(TRIM("BRAND")) IN ('fa', 'factory') THEN 1
                    ELSE 0
                END
            ) AS IsFactory
        FROM
            FilteredData
        GROUP BY
            external_customer_id
    ),
    customer_summary as (
        select
            cs.mastercustomerid as c_mastercustomerid,
            enrolled_at::date AS "Loyalty SignUp Date",
            'Ecomm' AS "Loyalty SignUp Channel",
            case
                when be.fiscalweek is not null
                and bot_enrolled_flag = 'N' then TO_VARCHAR(c_loyaltysignupdate, 'YYYYMMDD')
                when be.fiscalweek is null then TO_VARCHAR(c_loyaltysignupdate, 'YYYYMMDD')
            end AS "Loyalty Signup Date Id",
            IsJcrew,
            IsFactory
        from
            CDP_JC.PUBLIC.CUSTOMERSUMMARY CS
            join final_enrolled fe on fe.mastercustomerid = cs.mastercustomerid
            left join cdp.public.timesummary ts on fe.enrolled_at::date = ts.dateinunix::date
            left join bot_enrollment_week be on ts.fiscalyear = be.fiscalyear
            and be.fiscalweek = ts.fiscalweek
        union
        SELECT
            cs.mastercustomerid as c_mastercustomerid,
            IFF(MB.external_customer_id IS NOT NULL,c_loyaltysignupdate::DATE,NULL) AS "Loyalty SignUp Date",
            IFF(MB.external_customer_id IS NOT NULL,'Stores',NULL) AS "Loyalty SignUp Channel",
            IFF(MB.external_customer_id IS NOT NULL,TO_VARCHAR(c_loyaltysignupdate,'YYYYMMDD'),NULL) AS "Loyalty Signup Date Id",
            IsJcrew,
            IsFactory
            FROM CDP_JC.PUBLIC.CUSTOMERSUMMARY CS
            left join cdp.public.timesummary ts on cs.c_loyaltysignupdate::date = ts.dateinunix::date
            left JOIN MAPBRAND MB ON CS.C_LOYALTYID = MB.external_customer_id
        where
            not exists (
                select
                    1
                from
                    final_enrolled fe
                where
                    fe.mastercustomerid = cs.mastercustomerid
            )
    )
    SELECT DISTINCT
        'JCFA'                                                    AS "Source",
        c_customersummary.MASTERCUSTOMERID,
        ids."Customer Id"                                         AS MASTERCUSTOMERKEY,
        dg."Gender"                                                 AS "Gender",
        dg."Age"                                                    AS "Age",
        dg.birth_year                                             AS "Birth Year",
        dg."Age Generations",
        dg."HHI",
        dg."Marital Status",
        dg.gender_sort as "Gender Sort",
        dg.age_generation_sort as "Age Generation Sort",
        dg."HHI Buckets",
        dg."HHI Buckets Sort",
        case when dg.c_mastercustomerid is not null then 'Yes' else 'No' end as "Demographic Flag",
        (CASE WHEN c_customersummary.c_employeeFlag = 'Y' THEN 'Yes' ELSE 'No' END) AS "Employee Flag",
        CASE WHEN c_customersummary.c_employeeflag = 'Y' AND TO_DATE(c_customersummary.c_employeeenddate) IS NULL THEN 'Included' ELSE 'Excluded' END AS "Current Employee",
        (CASE WHEN c_customersummary.c_suspectFlag = 'Y' THEN 'Yes' ELSE 'No' END) AS "Suspect Flag",
        BUYERIDENTIFICATION                                       AS "Buyer Identification",
        (CASE WHEN c_customersummary.c_loyaltyFlag = 'Y' THEN 'Loyalty' ELSE 'Non-Loyalty' END) AS "Loyalty Flag",
        "Loyalty SignUp Channel"                                    AS "Loyalty Signup Channel",
        CASE WHEN C_LOYALTYTIER IN ('Green', 'Navy', 'Gold') THEN C_LOYALTYTIER ELSE 'Non-Loyalty' END AS "Loyalty Tier",
        CASE WHEN C_LOYALTYTIER IN ('Green', 'Navy', 'Gold') THEN C_LOYALTYTIER ELSE 'Non-Loyalty' END AS "Loyalty Sub Tier",
        c_customersummary.c_rewardDollarsAvailable                AS "Reward Dollars Available",
        TO_DATE(C_LASTREDEMPTIONDATE)                             AS "Customer Loyalty Last Redemption Date",
        "Loyalty Signup Date Id"      AS "Customer Loyalty Signup Date",
        NULL                                                      AS "DS Department Affinity 1 (MW)",
        C_DSDEPARTMENTAFFINITY1JC                                 AS "DS Department Affinity 1 (JC)",
        C_DSDEPARTMENTAFFINITY1FA                                 AS "DS Department Affinity 1 (FA)",
        NULL                                                      AS "DS Department Affinity 2 (MW)",
        C_DSDEPARTMENTAFFINITY2JC                                 AS "DS Department Affinity 2 (JC)",
        C_DSDEPARTMENTAFFINITY2FA                                 AS "DS Department Affinity 2 (FA)",
        NULL                                                      AS "DS Department Affinity 3 (MW)",
        C_DSDEPARTMENTAFFINITY3JC                                 AS "DS Department Affinity 3 (JC)",
        C_DSDEPARTMENTAFFINITY3FA                                 AS "DS Department Affinity 3 (FA)",
        NULL                                                      AS "DS Discount Sensitivity Segment (MW)",
        C_DSDISCOUNTSENSITIVITYSEGMENTJC                          AS "DS Discount Sensitivity Segment (JC)",
        C_DSDISCOUNTSENSITIVITYSEGMENTFA                          AS "DS Discount Sensitivity Segment (FA)",
        NULL                                                      AS "DS Churn Segment (MW)",
        C_DSCHURNSEGMENTJC                                        AS "DS Churn Segment (JC)",
        C_DSCHURNSEGMENTFA                                        AS "DS Churn Segment (FA)",
        NULL                                                      AS "DS Class Affinity 1",
        NULL                                                      AS "DS Class Affinity 2",
        NULL                                                      AS "DS Class Affinity 3",
        CASE
            WHEN (c_customersummary.C_PLCCFLAG = 'Y' AND (c_customersummary.C_PLCCCLOSEDATE IS NULL OR DATE(c_customersummary.C_PLCCCLOSEDATE) IN ('9999-01-01', '1900-01-01')))
              OR (c_customersummary.C_COBRANDFLAG = 'Y' AND (c_customersummary.C_COBRANDCLOSEDATE IS NULL OR DATE(c_customersummary.C_COBRANDCLOSEDATE) IN ('9999-01-01')))
            THEN 'JCCC Cardholders' ELSE 'Non-JCCC Cardholders'
        END                                                       AS "Current JCCC CreditCardHolder",
        CASE WHEN c_customersummary.C_PLCCFLAG = 'Y' AND (c_customersummary.C_PLCCCLOSEDATE IS NULL OR DATE(c_customersummary.C_PLCCCLOSEDATE) IN ('9999-01-01', '1900-01-01')) THEN 'Yes' ELSE 'No' END AS "Current PLCC CreditCardHolder",
        CASE WHEN c_customersummary.C_COBRANDFLAG = 'Y' AND (c_customersummary.C_COBRANDCLOSEDATE IS NULL OR DATE(c_customersummary.C_COBRANDCLOSEDATE) IN ('9999-01-01')) THEN 'Yes' ELSE 'No' END AS "Current Cobrand CreditCardHolder",
        CASE
            WHEN "Current PLCC CreditCardHolder" = 'Yes' AND "Current Cobrand CreditCardHolder" = 'Yes' THEN 'PLCC & Co-brand'
            WHEN "Current PLCC CreditCardHolder" = 'Yes' THEN 'PLCC'
            WHEN "Current Cobrand CreditCardHolder" = 'Yes' THEN 'Co-brand'
            ELSE 'None'
        END                                                       AS "Current JCCC Cardholder Type",
        C_PLCCFLAG                                                AS "PLCC Flag",
        C_CoBRANDFLAG                                             AS "CoBrand Flag",
        TO_DATE(C_PLCCSIGNUPDATE)                                 AS "PLCC Sign Up Date",
        TO_DATE(C_PLCCCLOSEDATE)                                  AS "PLCC Close Date",
        TO_DATE(C_COBRANDSIGNUPDATE)                              AS "CoBrand Sign Up Date",
        TO_DATE(C_COBRANDCLOSEDATE)                               AS "CoBrand Close Date",
        NULL                                                      AS "SFMC MW OPT in",
        CASE WHEN SFMC_JC_OPT_IN = 'Yes' THEN 'Yes' ELSE 'No' END AS "SFMC JC OPT in",
        CASE WHEN SFMC_FA_OPT_IN = 'Yes' THEN 'Yes' ELSE 'No' END AS "SFMC FA OPT in",
        CASE WHEN (c_customersummary.donotemail <> 'Y' OR c_customersummary.donotemail IS NULL) AND c_customersummary.emailstatus IN ('U','V') AND (c_customersummary.c_donotemailjc <> 'Y' OR c_customersummary.c_donotemailjc IS NULL) THEN 'Y' ELSE 'N' END AS JC_EMAILABLE,
        CASE WHEN (c_customersummary.donotemail <> 'Y' OR c_customersummary.donotemail IS NULL) AND c_customersummary.emailstatus IN ('U','V') AND (c_customersummary.c_donotemailfa <> 'Y' OR c_customersummary.c_donotemailfa IS NULL) THEN 'Y' ELSE 'N' END AS FA_EMAILABLE,
        NULL                                                      AS "Close Store",
        NULL                                                      AS "Distance to Closest Store",
        NULL                                                      AS "Primary Store",
        NULL                                                      AS "Do Not Mail",
        CASE WHEN SFMC_JC_OPT_IN = 'Yes' THEN 1 ELSE 2 END AS "SFMC JC OPT in Sort",
        CASE WHEN SFMC_FA_OPT_IN = 'Yes' THEN 1 ELSE 2 END AS "SFMC FA OPT in Sort",
        NULL AS "SFMC MW OPT in Sort",
        CASE
            WHEN "Current PLCC CreditCardHolder" = 'Yes' AND "Current Cobrand CreditCardHolder" = 'Yes' THEN 3
            WHEN "Current PLCC CreditCardHolder" = 'Yes' THEN 1
            WHEN "Current Cobrand CreditCardHolder" = 'Yes' THEN 2
            ELSE 4
        END AS "Current JCCC Cardholder Type Sort",
        CASE WHEN JC_EMAILABLE = 'Y' THEN 1 ELSE 2 END AS "JC EMAILABLE Sort",
        CASE WHEN FA_EMAILABLE = 'Y' THEN 1 ELSE 2 END AS "FA EMAILABLE Sort",
        CASE WHEN "Suspect Flag" = 'Yes' THEN 1 ELSE 2 END AS "Suspect Flag Sort",
        CASE WHEN ISJCREW = 1 THEN 'J.Crew' WHEN ISFACTORY = 1 THEN 'Factory' ELSE NULL END AS "Enrollment Brand",
        CASE WHEN ISJCREW = 1 THEN 1 WHEN ISFACTORY = 1 THEN 2 ELSE NULL END AS "Enrollment Brand Sort",
        MD5(
            COALESCE(TO_CHAR(CLOSESTSTORE), '') || '|' ||
            COALESCE(TO_CHAR(C_CLOSESTSTOREFA), '') || '|' ||
            COALESCE(TO_CHAR(C_CLOSESTSTOREJC), '') || '|' ||
            COALESCE(TO_CHAR(CLOSESTSTOREDISTANCEGROUP), '') || '|' ||
            COALESCE(TO_CHAR(C_DISTANCETOCLOSESTSTOREFA), '') || '|' ||
            COALESCE(TO_CHAR(C_DISTANCETOCLOSESTSTOREJC), '') || '|' ||
            COALESCE(TO_CHAR(PRIMARYSTORE), '') || '|' ||
            COALESCE(TO_CHAR(C_PRIMARYPHYSICALSTOREJC), '') || '|' ||
            COALESCE(TO_CHAR(C_PRIMARYPHYSICALSTOREFA), '') || '|' ||
            COALESCE(TO_CHAR(PRIMARYORGANIZATION), '')
        )                                                         AS STORE_HASH_KEY
    FROM CDP_JC.PUBLIC.CUSTOMERSUMMARY c_customersummary
    JOIN edw_marketing_prd.rpt.mastercustomer_ids ids ON c_customersummary.mastercustomerid = ids.mastercustomerid AND ids."Source" = 2
    left join customer_summary cs on c_customersummary.mastercustomerid = cs.c_mastercustomerid 
    LEFT JOIN SFMC_OPT_IN S ON c_customersummary.MasterCustomerID = S.MasterCustomerID
    LEFT JOIN demographic dg ON c_customersummary.mastercustomerid = dg.c_mastercustomerid;

    ----------------------------------------STORE PREFERENCE TABLE---------------------------------------------

    CREATE OR REPLACE TABLE EDW_MARKETING.TEST."Customer - Store Preference ADHOC" AS
        SELECT DISTINCT
            NULL AS "Close Store MW",
            NULL AS "Distance to Closest Store MW",
            NULL AS "Primary Store MW",
            NULL AS "Preferred Store of Purchase (MW)",
            CLOSESTSTORE AS "Close Store",
            C_CLOSESTSTOREFA AS "Closest Store (Factory)",
            C_CLOSESTSTOREJC AS "Closest Store (JCrew)",
            CLOSESTSTOREDISTANCEGROUP AS "Distance to Closest Store",
            C_DISTANCETOCLOSESTSTOREFA AS "Distance to Closest Store (Factory)",
            C_DISTANCETOCLOSESTSTOREJC AS "Distance to Closest Store (JCrew)",
            PRIMARYSTORE AS "Primary Store",
            CONCAT(C_PRIMARYPHYSICALSTOREJC, ' - ', B.LEVEL3NAME) AS "Preferred Store of Purchase (JCrew)",
            CONCAT(C_PRIMARYPHYSICALSTOREFA, ' - ', C.LEVEL3NAME) AS "Preferred Store of Purchase (Factory)",
            PRIMARYORGANIZATION AS "Primary Sales Channel",
            MD5(
                COALESCE(TO_CHAR(CLOSESTSTORE), '') || '|' ||
                COALESCE(TO_CHAR(C_CLOSESTSTOREFA), '') || '|' ||
                COALESCE(TO_CHAR(C_CLOSESTSTOREJC), '') || '|' ||
                COALESCE(TO_CHAR(CLOSESTSTOREDISTANCEGROUP), '') || '|' ||
                COALESCE(TO_CHAR(C_DISTANCETOCLOSESTSTOREFA), '') || '|' ||
                COALESCE(TO_CHAR(C_DISTANCETOCLOSESTSTOREJC), '') || '|' ||
                COALESCE(TO_CHAR(PRIMARYSTORE), '') || '|' ||
                COALESCE(TO_CHAR(C_PRIMARYPHYSICALSTOREJC), '') || '|' ||
                COALESCE(TO_CHAR(C_PRIMARYPHYSICALSTOREFA), '') || '|' ||
                COALESCE(TO_CHAR(PRIMARYORGANIZATION), '')
            ) AS Store_hash_key
        FROM CDP_JC.PUBLIC.CUSTOMERSUMMARY A
        LEFT JOIN CDP_JC.PUBLIC.ORGANIZATIONSUMMARY B ON A.C_PRIMARYPHYSICALSTOREJC = B.ID
        LEFT JOIN CDP_JC.PUBLIC.ORGANIZATIONSUMMARY C ON A.C_PRIMARYPHYSICALSTOREFA = C.ID;

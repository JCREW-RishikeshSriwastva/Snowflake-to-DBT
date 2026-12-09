-- Dev copy of RPT."Adhoc_Customer_MW", taken from the DEPLOYED USP_POPULATE_ADHOC_CUSTOMER_MW (EDW_MARKETING_PRD.XFRM).
-- Logic is the procedure's CREATE TABLE statements unchanged; only the target tables are renamed.
-- All sources stay on the prod tables. Output: EDW_MARKETING.TEST."Adhoc_Customer_MW" and EDW_MARKETING.TEST."Customer - Store Preference MW ADHOC"

USE ROLE EDW_MARKETING_READ_WRITE_ROLE;
USE WAREHOUSE EDW_MARKETING_S_WH;
USE DATABASE EDW_MARKETING;
USE SCHEMA TEST;


    CREATE OR REPLACE TABLE EDW_MARKETING.TEST."Adhoc_Customer_MW" AS
    WITH DATE_CONVERTED AS (
        SELECT
            A.MASTERCUSTOMERID,
            A.TransactionID,
            A.SubType,
            TO_DATE(A.TransactionDate) AS txn_date,
            A.SaleRevenue,
            A.OrganizationID
        FROM CDP.PUBLIC.TRANSACTIONSUMMARY A
    ),
    SFMC_OPT_IN AS (
        SELECT DISTINCT
            mc.mastercustomerid, 'Yes' as SFMC_OPT_IN
        FROM salesforce.sfc_core.contact as c
        LEFT JOIN cdp.public.mastercustomer as mc
            ON mc.customerid = c.id
        WHERE c.mw_optin_c = 'TRUE'
          AND c.mw_optin_update_date_c is not NULL
    ),
    AGG_AND_BRAND AS (
        SELECT
            D.MASTERCUSTOMERID,
            CASE WHEN (COUNT(DISTINCT CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                        AND D.txn_date >= DATEADD(MONTH, -12, CURRENT_DATE())
                                        AND os.c_brand = 'JC'
                                    THEN D.TransactionID END) >= 1)
                    AND
                    (COUNT(DISTINCT CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                        AND D.txn_date >= DATEADD(MONTH, -12, CURRENT_DATE())
                                        AND os.c_brand = 'FA'
                                    THEN D.TransactionID END) >= 1) THEN 'Yes' ELSE 'No' END AS "Portfolio Customer Flag P12M",
            CASE WHEN (COUNT(DISTINCT CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                        AND D.txn_date >= DATE_TRUNC('YEAR', CURRENT_DATE())
                                        AND os.c_brand = 'JC'
                                    THEN D.TransactionID END) >= 1)
                    AND
                    (COUNT(DISTINCT CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                        AND D.txn_date >= DATE_TRUNC('YEAR', CURRENT_DATE())
                                        AND os.c_brand = 'FA'
                                    THEN D.TransactionID END) >= 1) THEN 'Yes' ELSE 'No' END AS "Portfolio Customer Flag FYTD",
            CASE WHEN (COUNT(DISTINCT CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                        AND os.c_brand = 'JC'
                                    THEN D.TransactionID END) >= 1)
                    AND
                    (COUNT(DISTINCT CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                        AND os.c_brand = 'FA'
                                    THEN D.TransactionID END) >= 1) THEN 'Yes' ELSE 'No' END AS "Portfolio Customer Flag Lifetime",
            CASE
                WHEN SUM(CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                AND D.txn_date >= DATEADD(MONTH, -12, CURRENT_DATE())
                                AND LOWER(OS.c_brand) = 'jc'
                        THEN D.SaleRevenue ELSE 0 END) > 0
                THEN 'JCrew'
                WHEN SUM(CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                AND D.txn_date >= DATEADD(MONTH, -12, CURRENT_DATE())
                                AND LOWER(OS.c_brand) = 'fa'
                        THEN D.SaleRevenue ELSE 0 END) > 0
                THEN 'Factory'
                ELSE NULL
            END AS "Primary Spend Brand P12M",
            CASE
                WHEN SUM(CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                AND D.txn_date >= DATE_TRUNC('YEAR', CURRENT_DATE())
                                AND LOWER(OS.c_brand) = 'jc'
                        THEN D.SaleRevenue ELSE 0 END) > 0
                THEN 'JCrew'
                WHEN SUM(CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                AND D.txn_date >= DATE_TRUNC('YEAR', CURRENT_DATE())
                                AND LOWER(OS.c_brand) = 'fa'
                        THEN D.SaleRevenue ELSE 0 END) > 0
                THEN 'Factory'
                ELSE NULL
            END AS "Primary Spend Brand FYTD",
            CASE
                WHEN SUM(CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                AND LOWER(OS.c_brand) = 'jc'
                        THEN D.SaleRevenue ELSE 0 END) > 0
                THEN 'JCrew'
                WHEN SUM(CASE WHEN D.SubType IN ('Shipped', 'Demand')
                                AND LOWER(OS.c_brand) = 'fa'
                        THEN D.SaleRevenue ELSE 0 END) > 0
                THEN 'Factory'
                ELSE NULL
            END AS "Primary Spend Brand Lifetime",
            CASE
                WHEN COUNT(DISTINCT CASE WHEN LOWER(OS.Type) = 'digital' THEN 1 END) > 0
                 AND COUNT(DISTINCT CASE WHEN LOWER(OS.Type) = 'physical' THEN 1 END) > 0
                THEN 'Yes'
                ELSE 'No'
            END AS "Omni Customer Flag"
        FROM DATE_CONVERTED D
        LEFT JOIN CDP_JC.PUBLIC.ORGANIZATIONSUMMARY OS
            ON D.OrganizationID = OS.ID
        GROUP BY D.MASTERCUSTOMERID
    ),
    demographic as (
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
        FROM ds.public.mw_tu_demos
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
            'MW' as brand
        from 
            (select *
            from loyalty.mw_prd.prd_mw_customers
            where status = 'active'
                and loyalty_customer_id not in (select loyalty_customer_id from loyalty.mw_prd.prd_mw_delete UNION select victim_loyalty_customer_id from loyalty.mw_prd.prd_mw_merge)
            qualify max(date(record_created_date)) over (partition by external_customer_id) = date(record_created_date)) as l
        left join cdp.public.customer as c on c.c_loyaltyid = l.external_customer_id
        left join cdp.public.mastercustomer as mc on mc.customerid = c.id
        left join cdp.public.timesummary as cal on date(cal.dateinunix) = date(l.enrolled_at)
        where (cal.fiscalyear >= 2024 and date(cal.dateinunix) <= (select last_completed_fw_end from last_fw_end_date))
            and l.channel = 'online'
    ),
    
    welcome_bounces as
    (
    select distinct 
        emailaddress, 
        'Y' as mw_welcome_bounce_flag 
    from cdp_prod.raw.mw_bounces 
    where sendid in 
        (select distinct sendid 
        from cdp_prod.raw.mw_sendjobs 
        where emailname in ('Welcome_1_MW_2025_T1','MW_Welcome_Dynamic_T2','MW_Welcome_Dynamic_T3','MW_Welcome_Dynamic_T4_NonPurc','2024_MW_Welcome_T1_CallCenter','2024_MW_Welcome_T1_Footer','2024_MW_Welcome_T1_InsiderWeb',
                            '2024_MW_Welcome_T1_Resale','2024_MW_Welcome_T1_StorePOS','2024_MW_Welcome_T1_Sweeps','2024_MW_Welcome_T2','2024_MW_Welcome_T3','2024_MW_Welcome_T4','LoyaltyWelcome_SignedUpCallCe',
                            'LoyaltyWelcome_SignedUpInStor','LoyaltyWelcome_SignedUpOnline'))
    ),
    enrollments as
    (
        select distinct
            l.*,
            case when b.mw_welcome_bounce_flag = 'Y' then 'Y' else 'N' end as welcome_bounce_flag
        from loyalty_signups as l
        left join welcome_bounces as b on UPPER(b.emailaddress) = UPPER(l.email)
        order by l.mastercustomerid, l.external_customer_id
    ),
    
    remove_duplicates as (
        select
            *,
            case when welcome_bounce_flag = 'N' then 'N' else 'Y' end as bot_enrolled_flag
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
        lpad(fiscalweek::varchar, 2, '0') as fiscalweek
        from
            enrollments
        group by
            all
        having count(
                distinct case
                    when welcome_bounce_flag = 'N' then external_customer_id
                    else NULL
                end
            )::float / nullif(count(distinct external_customer_id), 0) < 0.9
    ),
    
    customer_summary as
    (
            select
            cs.mastercustomerid,
            'Ecomm' AS c_loyaltysignupchannel,
            case
                when be.fiscalweek is not null
                and bot_enrolled_flag = 'N' then to_varchar(c_loyaltysignupdate, 'YYYYMMDD')
                when be.fiscalweek is null then to_varchar(c_loyaltysignupdate, 'YYYYMMDD')
            end AS c_loyaltysignupdate
        from
            cdp.public.customersummary cs
            join remove_duplicates fe on fe.mastercustomerid = cs.mastercustomerid
            left join cdp.public.timesummary ts on fe.enrolled_at::date = ts.dateinunix::date
            left join bot_enrollment_week_mw be on ts.fiscalyear = be.fiscalyear and be.fiscalweek = ts.fiscalweek
            
        UNION
        
        SELECT
            cs.mastercustomerid,
            case when c_loyaltysignupchannel = 'POS' then 'Stores' end as c_loyaltysignupchannel,
            to_varchar(c_loyaltysignupdate, 'YYYYMMDD') as c_loyaltysignupdate,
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
    )
    SELECT DISTINCT
        'MW'                                        AS "Source",
        c_customersummary.MASTERCUSTOMERID,
        "Customer Id" AS MASTERCUSTOMERKEY,
        dg."Gender",
        dg."Age",
        dg.birth_year                                 AS "Birth Year",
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
        BUYERIDENTIFICATION                           AS "Buyer Identification",
        (CASE WHEN c_customersummary.c_loyaltyFlag = 'Y' THEN 'Loyalty' ELSE 'Non-Loyalty' END) AS "Loyalty Flag",
        cs.C_LOYALTYSIGNUPCHANNEL                        AS "Loyalty Signup Channel",
        CASE 
            WHEN lower(C_LOYALTYTIER) LIKE '%insider%' then 'Insider'
            WHEN lower(C_LOYALTYTIER) LIKE '%star%' then 'Star'
            WHEN lower(C_LOYALTYTIER) LIKE '%icon+%' then 'Icon+'
            WHEN lower(C_LOYALTYTIER) LIKE '%icon%' then 'Icon'
            ELSE 'Non-Loyalty'
        END AS "Loyalty Tier",
        CASE 
            WHEN lower(C_LOYALTYTIER) LIKE '%insider%' then 'Insider'
            WHEN lower(C_LOYALTYTIER) LIKE '%star%' then 'Star'
            WHEN lower(C_LOYALTYTIER) LIKE '%icon%' then 'Icon'
            ELSE 'Non-Loyalty'
        END AS "Loyalty Sub Tier",
        c_customersummary.c_rewardDollarsAvailable    AS "Reward Dollars Available",
        TO_DATE(C_LASTREDEMPTIONDATE)                 AS "Customer Loyalty Last Redemption Date",
        cs.c_loyaltysignupdate                        AS "Customer Loyalty Signup Date",
        C_DSDEPARTMENTAFFINITY1                       AS "DS Department Affinity 1 (MW)",
        NULL                                          AS "DS Department Affinity 1 (JC)",
        NULL                                          AS "DS Department Affinity 1 (FA)",
        C_DSDEPARTMENTAFFINITY2                       AS "DS Department Affinity 2 (MW)",
        NULL                                          AS "DS Department Affinity 2 (JC)",
        NULL                                          AS "DS Department Affinity 2 (FA)",
        C_DSDEPARTMENTAFFINITY3                       AS "DS Department Affinity 3 (MW)",
        NULL                                          AS "DS Department Affinity 3 (JC)",
        NULL                                          AS "DS Department Affinity 3 (FA)",
        C_DSDISCOUNTSENSITIVITYSEGMENT                AS "DS Discount Sensitivity Segment (MW)",
        NULL                                          AS "DS Discount Sensitivity Segment (JC)",
        NULL                                          AS "DS Discount Sensitivity Segment (FA)",
        C_DSCHURNSEGMENT                              AS "DS Churn Segment (MW)",
        NULL                                          AS "DS Churn Segment (JC)",
        NULL                                          AS "DS Churn Segment (FA)",
        C_DSCLASSAFFINITY1                            AS "DS Class Affinity 1",
        C_DSCLASSAFFINITY2                            AS "DS Class Affinity 2",
        C_DSCLASSAFFINITY3                            AS "DS Class Affinity 3",
        NULL                                          AS "Current JCCC CreditCardHolder",
        NULL                                          AS "Current PLCC CreditCardHolder",
        NULL                                          AS "Current Cobrand CreditCardHolder",
        NULL                                          AS "Current JCCC Cardholder Type",
        NULL                                          AS "PLCC Flag",
        NULL                                          AS "CoBrand Flag",
        NULL::DATE                                    AS "PLCC Sign Up Date",
        NULL::DATE                                    AS "PLCC Close Date",
        NULL::DATE                                    AS "CoBrand Sign Up Date",
        NULL::DATE                                    AS "CoBrand Close Date",
        CASE WHEN SFMC_OPT_IN = 'Yes' THEN 'Yes' ELSE 'No' END AS "SFMC MW OPT in",
        NULL                                          AS "SFMC JC OPT in",
        NULL                                          AS "SFMC FA OPT in",
        NULL                                          AS "JC_EMAILABLE",
        NULL                                          AS "FA_EMAILABLE",
        CLOSESTSTORE                                  AS "Close Store",
        CLOSESTSTOREDISTANCEGROUP                     AS "Distance to Closest Store",
        PRIMARYSTORE                                  AS "Primary Store",
        DONOTMAIL                                     AS "Do Not Mail",
        NULL AS "SFMC JC OPT in Sort",
        NULL AS "SFMC FA OPT in Sort",
        CASE WHEN SFMC_OPT_IN = 'Yes' THEN 1 ELSE 2 END AS "SFMC MW OPT in Sort",
        NULL AS "Current JCCC Cardholder Type Sort",
        NULL AS "JC EMAILABLE Sort",
        NULL AS "FA EMAILABLE Sort",
        CASE WHEN "Suspect Flag" = 'Yes' THEN 1 ELSE 2 END AS "Suspect Flag Sort",
        CASE WHEN cs.c_loyaltysignupdate IS NOT NULL THEN 'Madewell' END AS "Enrollment Brand",
        CASE WHEN cs.c_loyaltysignupdate IS NOT NULL THEN 3 END AS "Enrollment Brand Sort",
        MD5(
            'MW' || '|' ||
            COALESCE(TO_CHAR(CLOSESTSTORE), '') || '|' ||
            COALESCE(TO_CHAR(CLOSESTSTOREDISTANCEGROUP), '') || '|' ||
            COALESCE(TO_CHAR(PRIMARYSTORE), '')
        )                                             AS "STORE_HASH_KEY"
    FROM CDP.PUBLIC.CUSTOMERSUMMARY c_customersummary
    JOIN edw_marketing_prd.rpt.mastercustomer_ids ids
        ON c_customersummary.mastercustomerid = ids.mastercustomerid AND "Source" = 1
    LEFT JOIN customer_summary cs
        ON c_customersummary.mastercustomerid = cs.MASTERCUSTOMERID
    LEFT JOIN demographic dg
        ON c_customersummary.mastercustomerid = dg.c_mastercustomerid
    LEFT JOIN AGG_AND_BRAND B
        ON c_customersummary.MASTERCUSTOMERID = B.MASTERCUSTOMERID
    LEFT JOIN SFMC_OPT_IN S
        ON c_customersummary.MasterCustomerID = S.MasterCustomerID;


        --------------------------------------------STORE PREFERENCE MW TABLE--------------------------------------

    CREATE OR REPLACE TABLE EDW_MARKETING.TEST."Customer - Store Preference MW ADHOC" AS
        SELECT DISTINCT
            NULL AS "Close Store",
            NULL AS "Closest Store (Factory)",
            NULL AS "Closest Store (JCrew)",
            NULL AS "Distance to Closest Store",
            NULL AS "Distance to Closest Store (Factory)",
            NULL AS "Distance to Closest Store (JCrew)",
            NULL AS "Primary Store",
            NULL AS "Preferred Store of Purchase (JCrew)",
            NULL AS "Preferred Store of Purchase (Factory)",
            NULL AS "Primary Sales Channel",
            CLOSESTSTORE AS "Close Store MW",
            CLOSESTSTOREDISTANCEGROUP AS "Distance to Closest Store MW",
            PRIMARYSTORE AS "Primary Store MW",
            CONCAT(PRIMARYSTORE, ' - ', B.LEVEL3NAME) AS "Preferred Store of Purchase (MW)",
            MD5(
                'MW' || '|' ||
                COALESCE(TO_CHAR(CLOSESTSTORE), '') || '|' ||
                COALESCE(TO_CHAR(CLOSESTSTOREDISTANCEGROUP), '') || '|' ||
                COALESCE(TO_CHAR(PRIMARYSTORE), '')
            ) AS Store_hash_key
        FROM CDP.PUBLIC.CUSTOMERSUMMARY A
        LEFT JOIN CDP.PUBLIC.ORGANIZATIONSUMMARY B ON A.PRIMARYSTORE = B.ID;

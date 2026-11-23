{{
  config(
    materialized = "view"
  )
}}

-- we use separate views for PBI/Reporting so
-- we can isloate the underlying table from the BI tool itself
-- add any reporting tool specific requirements or logic, that can flex without impact the underlying table
-- provide more business intuitive language for our columns (as these columns actually show up on a user drop downs and reports)


    SELECT
        
        -- this is the natural key, so we can always have a one column join from fact to dim
        LOCATION_KEY AS "Location Key"

        -- this is the basic code for the record (it will not include any distr channel concatenation)
        ,LOCATION_ID AS "Location ID"
        
        ,COMPANY_CODE AS "Company Code"
        ,BRAND_GRP AS "Brand Group"
        ,BRAND AS "Brand"

        ,case when BRAND = 'J.Crew' then '01'
              when BRAND = 'Factory' then '02'
              when BRAND = 'Madewell' then '03'
        end as "Brand ID"

        ,CHANNEL_FLAG AS "Channel Flag"
        ,DISTR_CHNL_ID AS "Distribution Channel ID"
        ,DISTR_CHNL AS "Distribution Channel"
        ,DISTR_CHNL_ID_NAME AS "Distribution Channel ID - Name"
        ,REGION_ID AS "Region ID"
        ,REGION AS "Region"
        ,REGION_ID_NAME AS "Region ID - Name"
        ,SUB_REGION_ID AS "Sub Region ID"
        ,SUB_REGION AS "Sub Region"
        --, CASE WHENSUB_REGION = 'NORTH REGION - FACTORY' THEN 'A NORTH REGION - FACTORY'
        --       WHENSUB_REGION = 'US FACTORY-OTHER' THEN 'Z US FACTORY-OTHER' 
        --       ELSE SUB_REGION END AS "Sub Region Sort"
        ,DISTRICT_ID AS "District ID"
        ,DISTRICT AS "District"
        ,DISTRICT_ID_NAME AS "District ID - Name"
        ,STORE_NUM AS "Store Number"
        ,STORE AS "Store"
        ,STORE_NUM_NAME AS "Store Number - Name"
        ,STORE_CAT AS "Store Category"
        ,STORE_COUNTRY AS "Store Country"
        ,STORE_CAT_ID AS "Store Category ID"
        ,LOCATION_TYPE_ID AS "Location Type ID"
        ,STORE_TYPE_ID AS "Store Type ID"
        ,STORE_SIZE AS "Store Size"
        ,MERCH_TYPE_ID AS "Merch Type ID"
        ,STORE_OPENED_DATE AS "Store Opened Date"
        ,STORE_COMP_IND AS "Store Comp Indicator"
        ,STORE_CLOSED_DATE AS "Store Closed Date"
        ,STORE_OPENED_YEAR AS "Store Opened Year"
        ,SHOES AS "Shoes"
        ,STORE_SHIP_ZONE AS "Store Ship Zone"
        ,LEAD_TIME AS "Lead Time"
        ,STORE_MON_OPEN_HRS AS "Store Monday Hour Open Hours"
        ,STORE_TUE_OPEN_HRS AS "Store Tuesday Hour Open Hours"
        ,STORE_WED_OPEN_HRS AS "Store Wednesday Open Hours"
        ,STORE_THU_OPEN_HRS AS "Store Thursday Hour Open Hours"
        ,STORE_FRI_OPEN_HRS AS "Store Friday Hour Open Hours"
        ,STORE_SAT_OPEN_HRS AS "Store Saturday Hour Open Hours"
        ,STORE_SUN_OPEN_HRS AS "Store Sunday Hour Open Hours"
        ,STORE_TIME_ZONE AS "Store Time Zone"
        ,STORE_PRE_OPEN_DATE AS "Store Pre Open Date"
        ,SUPPLYING_SITE AS "Supplying Site"
        ,STORE_STREET_NAME AS "Store Street Name"
        ,STORE_LOCATION AS "Store Location"
        ,STORE_STATE AS "Store State"
        ,STORE_POSTAL_CODE AS "Store Postal Code"
        ,STORE_TELEPHONE_NUM AS "Store Telephone Number"
        ,STORE_FAX_NUM AS "Store Fax Number"
        ,STORE_DIVISION_IND AS "Store Division Indicator"
        ,STORE_LATITUDE AS "Store Latitude"
        ,STORE_LONGITUTE AS "Store Longitute"
        ,MALL_RANK AS "Mall Rank"
        ,CLIENT_TYPE_ID AS "Client Type ID"
        ,STORE_SIZE_PROFILE_ID AS "Store Size Profile ID"
        ,STORE_LEVEL AS "Store Level ID"
        ,STORE_CONCEPT AS "Store Concept"
        ,ANNUAL_PLAN AS "Annual Plan"
        ,CURRENCY AS "Currency"
        ,LOCAL_CURRENCY AS "Local Currency"
        ,LOCATION_TYPE_ID AS "Location Type"
        ,STORE_TYPE AS "Store Type"
        ,MERCH_TYPE AS "Merch Type"
        ,CLIMATE_Q1 AS "Climate Q1 ID"
        ,CLIMATE_Q1 AS "Climate Q1"
        ,CLIMATE_Q2_ID AS "Climate Q2 ID"
        ,CLIMATE_Q2_ID AS "Climate Q2"
        ,CLIMATE_Q3 AS "Climate Q3"
        ,CLIMATE_Q4 AS "Climate Q4"
        ,CLIENT_TYPE AS "Client Type"
        ,STORE_SIZE_PROFILE AS "Store Size Profile"
        ,STORE_LEVEL_DESC AS "Store Level"
        ,TOTAL_SF AS "Total SF"
        ,W_SF AS "W SF"
        ,M_SF AS "M SF"
        ,CC_SF AS "CC SF"
        ,EMAIL_ADDR AS "Email Address"
        ,CONCESSION AS "Concession"
        ,CASE WHEN CONCESSION = 'CON' THEN 'Concession Locations only' ELSE 'Exclude Concession Locations' END AS "Concession Locations"
        ,CASE BRAND WHEN 'J.Crew' THEN 1 WHEN 'Fatory' THEN 2 ELSE 3 END AS "Brand Sort"

        ,CASH_TOP AS "Cash/Top"
        --,COMP_NONCOMP AS "Comp/Non Comp"
        ,COVID_CLOSE_DATE AS "Covid Close Date"
        ,COVID_REOPEN_DATE AS "Covid Re-Open Date"
        ,MEN_SUIT AS "Mens Suiting"
        --,PROT_CLOS_COMP_NONCOMP AS "Protest Closures Comp/NonComp"
        ,SEGM_FASH AS "Segment Fashion"
        ,SEGM_TRAF AS "Segment Traffic"
        ,STORE_KIDS_LVL AS "Store Kids Level"
        ,STORE_MALL_TYPE AS "Store Mall Type"
        ,STORE_MEN_LVL AS "Store M Level"
        ,STORE_WMN_LVL AS "Store W Level"
        ,WMN_SUIT AS "Womens Suiting"
        ,WMN_SWIM AS "Womens Swim"

        ,GENDER_TYPE AS "Store Gender"
        ,TOT_LVL AS "Total Level"

        ,DNM_MWS AS "Denim Annex"
        ,MWL_COZY_SHOP AS "MWL SIS/Cozy"
        ,MONOGRAM AS "Monogram"
        --,CASH_TOP AS "W Cash/Top"
        ,M_CASH_TOP AS "M Cash/Top"
        ,RESORT AS "Resort"
        ,MW_CASHM_RELUX AS "MW Cashmere Lux"
        ,MW_CASHM_RELUX AS "MW Lux"
        ,MW_SNKR_SHOP AS "MW Sneaker Shop"
        ,CUST_TYPE AS "Customer Type"
        ,PLUS AS "Plus"

        ,STORE_CITY AS "Store City"

        ,STR_W_LVL_CHG_DATE AS "Store W Level Change Date"
        ,STR_M_LVL_CHG_DATE AS "Store M Level Change Date"
        ,STR_K_LVL_CHG_DATE AS "Store K Level Change Date"
        ,ASSRT_CHG_DATE AS "Assortment Change Date"
        ,CONCEPT_CHG AS "Concept Change"
        ,CONCEPT_CHG_DATE AS "Concept Change Date"
        ,ASSRT_CHG AS "Assortment Change"
        ,CC_UNIFORM AS "CC Uniform"
        ,JC_SISTER_STR AS "JCrew Sister Store"
        ,MW_SISTER_STR AS "MW Sister Store"
        ,FTY_SISTER_STR AS "FTY Sister Store"
        ,EXP_FW_BAGS AS "Exp FW & Bags"
        ,WMNS_OUTERWEAR AS "Womens Outerwear"
        ,CONTROL AS "Control"


        ,CASE WHEN CHANNEL_FLAG = 'Wholesale' THEN 'Wholesale only' ELSE 'Exclude Wholesale' END AS "Wholesale"

        ,STORE_STREET_NAME || ' ' || STORE_LOCATION || ' ' || STORE_STATE || ' ' || STORE_POSTAL_CODE AS "Full Address"

        ,CASE WHEN REGION LIKE '%CLOSED%' THEN 'Closed Regions only' ELSE 'Exclude Closed Regions' END AS "Closed Regions"

        -- new store attributes
        ,COLLAB_STORES AS "Collab Stores"
        ,DRESS_GROUP AS "Dress Group"
        ,ES_CURBSIDE_PICK_UP_OPEN_DATE AS "ES/Curbside Pickup Open Date"
        ,MARKET AS "Market"
        ,MEN_S_LEVEL_BALANCE_OF_DEPTS AS "Mens Level - Balance of Depts"
        ,MEN_S_LEVEL_DENIM AS "Mens Level Denim"
        ,MEN_S_LEVEL_FW AS "Mens Level FW"
        ,MEN_S_SPECIALTY AS "Mens Specialty"
        ,PROMO_HOLDOUT_GROUP AS "Promo Holdout Group"
        ,SHORTS_GROUP AS "Shorts Group"
        ,TEMP_CLOSURE_DATE AS "Temp Closure Date"
        ,TEMP_RE_OPEN_DATE AS "Temp Re-Open Date"
        ,TEST_GROUP AS "Test Group"
        ,TOTAL_STORE_SF AS "Total Store SF"
        ,W_CASH_TOP AS "W Cash/Top"  -- new source
        ,W_DENIM_LEVEL AS "W Denim Level"

    FROM {{ ref('rpt_dim_location') }}


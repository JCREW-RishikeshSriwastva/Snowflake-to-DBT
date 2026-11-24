CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_ORGANIZATION_ADHOC()
RETURNS VARCHAR(100)
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE
    maxId INT DEFAULT 0;
BEGIN
        SELECT IFNULL(MAX(ORGANIZATIONID::INT), 0) INTO maxId
        FROM RPT."Organization ADHOC";

    -- Create the temporary table
    CREATE OR REPLACE TABLE Temp."Organization ADHOC" (
        "Id" VARCHAR(10),
        ORGANIZATIONID NUMBER(10,0),
        "Brand Name" VARCHAR(16777216),
        "Store Name" VARCHAR(16777216),
        "Store Id Name" VARCHAR(16777216),
        "Country" VARCHAR(16777216),
        "State" VARCHAR(16777216),
        "City" VARCHAR(16777216),
        "Store Open Date" DATE,
        "Store Open Year" NUMBER(38,0),
        "Store Opened FY" NUMBER(38,0),
        STATUS VARCHAR(16777216),
        "Store Type" VARCHAR(16777216),
        "Store Type Id" INT,
        "Type" VARCHAR(16777216),
        "Brand Sort" NUMBER(38,0),
        "Brand M&P Id" NUMBER(38,0),
        "Region" VARCHAR(16777216),
        "Sub Region" VARCHAR(16777216),
        "District" VARCHAR(16777216),
        "Store Opened Date" DATE,
        "Store Comp Indicator" VARCHAR(16777216),
        "Store Closed Date" DATE,
        "Store Concept" VARCHAR(16777216),
        "Store Comp Key" INT,
        "Store Comp Indicator ID" INT,
        "Brand" VARCHAR(16777216),
        "Actual Store Type" VARCHAR(16777216),
        "Store Concept ID" INT,
        "Store Comp Value" VARCHAR(16777216),
        "Channel Id" INT,
        "Brand ID" INT,
        "Last Modified Date" TIMESTAMP_NTZ(9)

    );


    
    INSERT INTO Temp."Organization ADHOC" (
        "Id",
        ORGANIZATIONID,
        "Brand Name",
        "Store Name",
        "Store Id Name",
        "Country",
        "State",
        "City",
        "Store Open Date",
        "Store Open Year",
        "Store Opened FY",
        STATUS,
        "Store Type",
        "Store Type Id",
        "Brand Sort",
        "Brand M&P Id",
        "Region",
        "Sub Region",
        "District",
        "Store Opened Date",
        "Store Comp Indicator",
        "Store Closed Date",
        "Store Concept",
        "Type",
        "Store Comp Key",
        "Store Comp Indicator ID",
        "Brand",
        "Actual Store Type",
        "Store Concept ID",
        "Store Comp Value",
        "Channel Id",
        "Brand ID"
    )

    -- Insert new data into the temporary table
    WITH CTE AS (
        SELECT DISTINCT 
            "Store Number",
            "Brand",
            "Region",
            "Sub Region",
            "District",
            "Store Opened Date",
            "Store Comp Indicator",
            "Store Closed Date",
            "Store Opened Year" as "Store Opened FY",
            CASE 
                WHEN "Store Concept" = ''VALUE CENTER'' THEN ''Value Center''
                WHEN "Store Concept" = ''OUTLET'' THEN ''Outlet''
                ELSE ''''
            END AS "Store Concept"
        FROM EDWPRD.RPT."Location"
        WHERE "Store Number" NOT IN (''LBDI'', ''LBDF'', ''LBDM'')
          AND "Store Number" IS NOT NULL
    ),
    ORG_SUMMARY AS (
        SELECT
            O.ID AS ORG_ID,
            OS.ORGANIZATIONID AS "Id",
            CASE 
                WHEN O.LEVEL1NAME = ''JCrew'' THEN ''J.Crew''
                ELSE O.LEVEL1NAME
            END AS "Brand Name", 
            O.LEVEL3NAME AS "Store Name",
            CONCAT(O.ID, '' - '', O.LEVEL3NAME) AS "Store Id Name",
            O.COUNTRY AS "Country",
            O.STATE AS "State",
            O.CITY AS "City",
            O.C_STOREOPENDATE::DATE AS "Store Open Date",
            YEAR(O.C_STOREOPENDATE) AS "Store Open Year",
            O.STATUS,
            CASE 
                WHEN O.TYPE = ''Physical'' THEN ''Retail''
                WHEN O.TYPE = ''Digital'' THEN ''Direct''
                ELSE O.TYPE
            END AS "Store Type", 
            CASE 
                WHEN O.TYPE = ''Physical'' THEN 1
                WHEN O.TYPE = ''Digital'' THEN 2
                ELSE 3
            END AS "Store Type Id",
            O.TYPE AS "Type"
        FROM CDP_JC.PUBLIC.ORGANIZATIONSUMMARY O
        LEFT JOIN RPT."Organization ADHOC" OS ON OS."Id" = O.ID

        UNION ALL

        SELECT 
            O.ID AS ORG_ID,
            OS.ORGANIZATIONID AS "Id",
            O.LEVEL1NAME AS "Brand Name", 
            O.LEVEL3NAME AS "Store Name",
            CONCAT(O.ID, '' - '', O.LEVEL3NAME) AS "Store Id Name",
            O.COUNTRY AS "Country",
            O.STATE AS "State",
            O.CITY AS "City",
            O.C_STOREOPENDATE::DATE AS "Store Open Date",
            YEAR(O.C_STOREOPENDATE) AS "Store Open Year",
            O.STATUS,
            CASE 
                WHEN O.TYPE = ''Physical'' THEN ''Retail''
                WHEN O.TYPE = ''Digital'' THEN ''Direct''
                ELSE O.TYPE
            END AS "Store Type", 
            CASE 
                WHEN O.TYPE = ''Physical'' THEN 1
                WHEN O.TYPE = ''Digital'' THEN 2
                ELSE 3
            END AS "Store Type Id",
            O.TYPE AS "Type"
        FROM CDP.PUBLIC.ORGANIZATIONSUMMARY O
        LEFT JOIN RPT."Organization ADHOC" OS ON OS."Id" = O.ID
    )
    
    SELECT
        T.ORG_ID AS "Id" ,
        "Id" AS ORGANIZATIONID,
        T."Brand Name",
        T."Store Name",
        T."Store Id Name",
        T."Country",
        T."State",
        T."City",
        T."Store Open Date",
        T."Store Open Year",
        L."Store Opened FY",
        T.STATUS,
        T."Store Type",
        T."Store Type Id",
        CASE 
            WHEN T."Brand Name" = ''J.Crew'' THEN 1
            WHEN T."Brand Name" = ''Factory'' THEN 2
            WHEN T."Brand Name" = ''Madewell'' THEN 3
        END AS "Brand Sort",
        CASE 
            WHEN T."Brand Name" = ''J.Crew'' THEN 2
            WHEN T."Brand Name" = ''Factory'' THEN 2
            WHEN T."Brand Name" = ''Madewell'' THEN 1
        END AS "Brand M&P Id",
        L."Region",
        L."Sub Region",
        L."District",
        L."Store Opened Date",
        CASE 
            WHEN L."Store Comp Indicator" IS NULL AND T.STATUS = ''CLOSED'' THEN ''X''
            ELSE L."Store Comp Indicator" 
        END AS "Store Comp Indicator",
        L."Store Closed Date",
        L."Store Concept",
         CASE
            WHEN "Type" = ''Digital'' THEN ''Ecomm''
            ELSE ''Stores''
        END AS "Type",

        CASE
            WHEN "Store Comp Indicator" = ''C'' THEN 1
            WHEN "Store Comp Indicator" = ''N'' THEN 2
            WHEN "Store Comp Indicator" = ''X'' THEN 3
            WHEN "Store Comp Indicator" = ''O'' THEN 4
            ELSE 0
        END AS "Store Comp Key",

        CASE              
            WHEN L."Store Comp Indicator" IS NULL AND T.STATUS = ''CLOSED'' THEN 3
            WHEN L."Store Comp Indicator" = ''C'' THEN 1
            WHEN L."Store Comp Indicator" = ''N'' THEN 2
            WHEN L."Store Comp Indicator" = ''X'' THEN 3
            WHEN L."Store Comp Indicator" = ''O'' THEN 4
            ELSE 0
        END :: INT AS "Store Comp Indicator ID",

        "Brand Name" AS "Brand",

        CASE
            WHEN "Type" = ''Digital'' THEN ''Ecomm''
            ELSE ''Stores''
        END AS "Actual Store Type",

        CASE
            WHEN "Store Concept" = ''Value Center'' THEN 1
            WHEN "Store Concept" = ''Outlet'' THEN 2
            ELSE 3
        END :: INT AS "Store Concept ID",

        CASE
            WHEN "Store Comp Indicator" = ''C'' THEN ''Comp Store''
            WHEN "Store Comp Indicator" = ''N'' THEN ''NSO''''s''
            WHEN "Store Comp Indicator" = ''X'' THEN ''Closed Store''
            WHEN "Store Comp Indicator" = ''O'' THEN ''Upcoming Store''
            ELSE NULL
        END AS "Store Comp Value",

        CASE
            WHEN "Type" = ''Stores'' THEN 1
            WHEN "Type" = ''Ecomm'' THEN 2
            ELSE 3
        END :: INT AS "Channel Id",

        CASE "Brand Name"
            WHEN ''J.Crew'' THEN 1
            WHEN ''Factory'' THEN 2
            WHEN ''Madewell'' THEN 3
        END AS "Brand ID"
    FROM ORG_SUMMARY T
    LEFT JOIN CTE L ON T.ORG_ID = L."Store Number" AND T."Brand Name" = L."Brand"; 
    

    -- Clear the target table if it exists
    DROP TABLE IF EXISTS RPT."Organization ADHOC";

    -- Rename the temporary table
    ALTER TABLE Temp."Organization ADHOC" RENAME TO RPT."Organization ADHOC";

    -- Update the Ids
    CREATE OR REPLACE TEMPORARY TABLE RankedData AS
    SELECT 
        "Id",
        ROW_NUMBER() OVER (ORDER BY "Id") + :maxId AS NewId
    FROM RPT."Organization ADHOC"
    WHERE "ORGANIZATIONID" IS NULL;

    
    UPDATE RPT."Organization ADHOC" AS T
    SET "ORGANIZATIONID" = RD.NewId
    FROM RankedData RD
    WHERE T."ORGANIZATIONID" IS NULL AND T."Id" = RD."Id";

    -- Return success message
    RETURN ''Table RPT."Organization ADHOC" created or replaced successfully.'';
END;
';

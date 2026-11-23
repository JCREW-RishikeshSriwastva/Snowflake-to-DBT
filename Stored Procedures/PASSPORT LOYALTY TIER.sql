CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_PASSPORT_LOYALTY_TIER()
RETURNS VARCHAR(100)
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE 
    LastCompletedDate number (8,0);
    CompletedYear number(8, 0);
    LastCompletedWeek number(8, 0);
    LastCompletedWeekDateId number(8, 0);
    StartDate number(8, 0);
    EndDate number(8, 0);

BEGIN
	LastCompletedDate := (
			SELECT MAX(ID)
			FROM CDP.PUBLIC.TIMESUMMARY TS
			WHERE TS.DATEINUNIX::DATE < CURRENT_DATE::DATE
				AND TS.FISCALDAYOFWEEK = 7
			);

	CompletedYear := (
			SELECT MAX(FISCALYEAR)
			FROM CDP.PUBLIC.TIMESUMMARY TS
			WHERE TS.DATEINUNIX::DATE < CURRENT_DATE::DATE
				AND TS.FISCALDAYOFWEEK = 7
			);

	LastCompletedWeek := (
			SELECT MAX(FISCALWEEK)
			FROM CDP.PUBLIC.TIMESUMMARY TS
			WHERE TS.DATEINUNIX::DATE < CURRENT_DATE::DATE
				AND FISCALYEAR = 2026
				AND TS.FISCALDAYOFWEEK = 7
			);

	LastCompletedWeekDateId := (
			SELECT MAX(ID)
			FROM CDP.PUBLIC.TIMESUMMARY TS
			WHERE TS.DATEINUNIX::DATE < CURRENT_DATE::DATE
				AND FISCALYEAR = 2026
				AND TS.FISCALDAYOFWEEK = 7
			);

	StartDate := (
			SELECT MAX(ID)
			FROM EDW_MARKETING_PRD.ANALYTICS.TIMESUMMARY
			WHERE FISCALYEAR = (
					SELECT FISCALYEAR
					FROM cdp.PUBLIC.TIMESUMMARY
					WHERE TO_DATE(DATEINUNIX) > CURRENT_DATE - 7
						AND TO_DATE(DATEINUNIX) <= CURRENT_DATE
						AND FISCALDAYOFWEEK = 7
					) - 2
				AND FISCALDAYOFMONTH = 1
				AND FISCALMONTH = 1
			);

	EndDate := (
			SELECT MAX(ID)
			FROM CDP.PUBLIC.TIMESUMMARY TS
			WHERE TS.DATEINUNIX::DATE < CURRENT_DATE::DATE
				AND TS.FISCALDAYOFWEEK = 7
			);

	--Truncting the table to perform full Load
	create or replace table TEMP."PASSPORT LOYALTY TIER" (
		 "Loyalty Tier" VARCHAR(16777216)
		,"Loyalty Flag" VARCHAR(16777216)
		,"Loyalty Tier Month" VARCHAR(16777216)
		,"Loyalty Tier Quarter" VARCHAR(16777216)
		,"Loyalty Tier Year" VARCHAR(16777216)
		,"Loyalty Tier Year LY" VARCHAR(16777216)
        ,"LW Loyalty Tier" VARCHAR(16777216)
		,"Date Key" NUMBER(38, 0)
		,"MasterCustomer ID" VARCHAR(16777216)
		,"MasterCustomer Transaction Sequence" NUMBER(38, 0)
		,"Last Modified Date" TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP()
	);

	-- Insert new data into the target table
	INSERT INTO TEMP."PASSPORT LOYALTY TIER" (
		"Loyalty Tier"
		,"Loyalty Flag"
		,"Loyalty Tier Month"
		,"Loyalty Tier Quarter"
		,"Loyalty Tier Year"
		,"Loyalty Tier Year LY"
        ,"LW Loyalty Tier"
		,"Date Key"
		,"MasterCustomer ID"
		,"MasterCustomer Transaction Sequence"
		)
	  --  WITH TIER_WEEK AS (
			-- SELECT mastercustomerid
			-- 	,DATE
			-- 	,fiscalyear
			-- 	,fiscalquarter
			-- 	,fiscalmonth
			-- 	,fiscalweek
			-- 	,loyalty_tier
			-- FROM rpt.mastercustomer_jc_snapshot_tier
			-- )
            
		WITH SNAPSHOT_DATE_MONTH AS (
			SELECT fiscalyear
				,fiscalmonth
				,max(dateinunix::DATE) AS DATE
			FROM cdp.PUBLIC.timesummary
			WHERE fiscalyear >= 2023
				AND id <= :LastCompletedWeekDateId
			GROUP BY ALL
			ORDER BY DATE
			)
            
		,BY_MONTH AS (
			SELECT *
			FROM rpt.mastercustomer_jc_snapshot_tier tw
			WHERE EXISTS (
                      SELECT 1
                      FROM SNAPSHOT_DATE_MONTH AS sm
                      WHERE sm.DATE = tw.DATE
                    )

			)
            
		,SNAPSHOT_DATE_QUARTER AS (
			SELECT fiscalyear
				,fiscalquarter
				,max(dateinunix::DATE) AS DATE
			FROM cdp.PUBLIC.timesummary
			WHERE fiscalyear >= 2023
				AND id <= :LastCompletedWeekDateId
			GROUP BY ALL
			)
            
		,BY_QUARTER AS (
			SELECT *
			FROM rpt.mastercustomer_jc_snapshot_tier tw
			WHERE EXISTS (
                  SELECT 1
                  FROM SNAPSHOT_DATE_QUARTER AS sm
                  WHERE sm.DATE = tw.DATE
                )
			)
            
		,SNAPSHOT_DATE_YEAR AS (
    			SELECT fiscalyear
    				,max(dateinunix::DATE) AS DATE
    			FROM cdp.PUBLIC.timesummary
    			WHERE fiscalyear IN (2023, 2026)
    				AND id <= :LastCompletedWeekDateId
    			GROUP BY ALL
			)
         ,prd_jc_customers_snapshot as
        (
            select
            top_tier_name,
            external_customer_id,
            fiscalyear,
            fiscalmonth,
            fiscalweek,
            fiscalquarter,
            dateinunix::date as date
            from
            loyalty.jc_prd.prd_jc_customers_snapshot
            join cdp.public.timesummary t ON date(snapshot_date) = date(dateinunix) and date(snapshot_date) in (date(''2026-01-31''), date(''2025-01-26''))
            where 1 = 1
            and external_customer_id is not null
        )
        ,customer as
        (
            select
            c_loyaltyid,
            id
            from
            cdp_jc.public.customer
            where 1 = 1
            and c_loyaltyid is not null
        )
        
        ,mastercustomer as
        (
            select
            mastercustomerid,
            customerid,
            from
            cdp_jc.public.mastercustomer
            where 1 = 1
            and customerid is not null
        )

        ,tier_2024_fy as
        (
            select
            *
            from
            (
              select
              l.*,
              mc.mastercustomerid
              from
              (
                select
                c.id,
                l.*
                from
                (
                    select * 
                    from
                        (select distinct
                            c.external_customer_id as loyalty_id,  
                            c.top_tier_name as loyalty_tier,  
                            c.fiscalyear, 
                            c.fiscalmonth,
                            c.fiscalquarter,
                            c.fiscalweek,
                            date,
                            case when c.top_tier_name = ''Green'' then 1 when c.top_tier_name = ''Navy'' then 2 when c.top_tier_name = ''Gold'' then 3 end as tier_sort
                        from prd_jc_customers_snapshot as c
                        )
                    qualify row_number() over (partition by loyalty_id, fiscalyear, fiscalweek order by tier_sort desc) = 1
                ) as l
                join customer as c on c.c_loyaltyid = l.loyalty_id
              )  l
              left join mastercustomer as mc on mc.customerid = l.id
              qualify rank() over (partition by mastercustomerid, fiscalyear, fiscalweek order by tier_sort desc) = 1
            )
            qualify rank() over (partition by mastercustomerid, fiscalyear, fiscalweek order by loyalty_id desc) = 1
        )
            
		,BY_YEAR AS (
    			SELECT *
    			FROM rpt.mastercustomer_jc_snapshot_tier tw
    			WHERE EXISTS (
                      SELECT 1
                      FROM SNAPSHOT_DATE_YEAR AS sm
                      WHERE sm.DATE = tw.DATE
                    )
                union
                select * from tier_2024_fy
			)
            
		,SNAPSHOT_DATE_YEAR_LY AS (
			SELECT fiscalyear
				,max(dateinunix::DATE) AS DATE
			FROM cdp.PUBLIC.timesummary
			WHERE fiscalyear = :CompletedYear - 1
				AND fiscalweek <= :LastCompletedWeek
			GROUP BY ALL
			)
            
		,BY_YEAR_LY AS (
			SELECT *
			FROM rpt.mastercustomer_jc_snapshot_tier tw
			WHERE EXISTS (
                  SELECT 1
                  FROM SNAPSHOT_DATE_YEAR_LY AS sm
                  WHERE sm.DATE = tw.DATE
                )
			)
            
		,transactionsummary AS (
			SELECT DISTINCT mastercustomerid
				,transactiontimestampfk
				,mastercustomertransactionsequence
			FROM cdp_jc.public.transactionsummary
			WHERE mastercustomerid <> ''-1''
				AND transactiontimestampfk >= :StartDate
				AND transactiontimestampfk <= :EndDate
			)
            
	SELECT DISTINCT COALESCE(csu.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier"
		,CASE 
			WHEN "Loyalty Tier" <> ''Non-Loyalty''
				THEN ''Loyalty''
			ELSE ''Non-Loyalty''
			END AS "Loyalty Flag"
		,COALESCE(csu_m.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier Month"
		,COALESCE(csu_q.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier Quarter"
		,COALESCE(csu_y.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier Year"
		,COALESCE(csu_ly.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier Year LY"
		,COALESCE(lw_tier.loyalty_tier, ''Non-Loyalty'') AS "LW Loyalty Tier"
		,T.id AS "Date Key"
		,TS.mastercustomerid AS "MasterCustomer ID"
		,TS.mastercustomertransactionsequence AS "MasterCustomer Transaction Sequence"
	FROM transactionsummary ts
	JOIN cdp.PUBLIC.timesummary t ON ts.transactiontimestampfk = t.id
	LEFT JOIN rpt.mastercustomer_jc_snapshot_tier csu ON ts.mastercustomerid = csu.mastercustomerid
		AND csu.fiscalyear = t.fiscalyear
		AND csu.fiscalweek = t.fiscalweek
	LEFT JOIN rpt.mastercustomer_jc_snapshot_tier lw_tier
        ON ts.mastercustomerid = lw_tier.mastercustomerid
        AND lw_tier.fiscalyear = t.fiscalyear
		AND lw_tier.fiscalweek = (t.fiscalweek - 1)
	LEFT JOIN BY_MONTH csu_m ON ts.mastercustomerid = csu_m.mastercustomerid
		AND csu_m.fiscalyear = t.fiscalyear
		AND csu_m.fiscalmonth = t.fiscalmonth
	LEFT JOIN BY_QUARTER csu_q ON ts.mastercustomerid = csu_q.mastercustomerid
		AND csu_q.fiscalyear = t.fiscalyear
		AND csu_q.fiscalquarter = t.fiscalquarter
	LEFT JOIN BY_YEAR csu_y ON ts.mastercustomerid = csu_y.mastercustomerid
		AND csu_y.fiscalyear = t.fiscalyear
	LEFT JOIN BY_YEAR_LY csu_ly ON ts.mastercustomerid = csu_ly.mastercustomerid
		AND csu_ly.fiscalyear = t.fiscalyear
        
        
    UNION

    SELECT 
    DISTINCT 
    COALESCE(csu.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier",
    CASE
        WHEN "Loyalty Tier" <> ''Non-Loyalty''
            THEN ''Loyalty''
        ELSE ''Non-Loyalty''
        END AS "Loyalty Flag"
    ,COALESCE(csu.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier Month"
    ,COALESCE(csu.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier Quarter"
    ,COALESCE(csu.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier Year"
    ,COALESCE(csu_ly.loyalty_tier, ''Non-Loyalty'') AS "Loyalty Tier Year LY"
	,COALESCE(csu.loyalty_tier, ''Non-Loyalty'') AS "LW Loyalty Tier"
    ,T.id AS "Date Key"
    ,TS.mastercustomerid AS "MasterCustomer ID"
    ,TS.mastercustomertransactionsequence AS "MasterCustomer Transaction Sequence"
    FROM cdp_jc.public.transactionsummary ts
    JOIN cdp_jc.public.timesummary t ON ts.transactiontimestampfk = t.id
    join rpt.date dt on ts.transactiontimestampfk = dt."Id" and "Completed Week Flag" = 0
    LEFT JOIN rpt.mastercustomer_jc_snapshot_tier csu ON ts.mastercustomerid = csu.mastercustomerid AND csu.fiscalyear = t.fiscalyear AND csu.fiscalweek = (t.fiscalweek - 1)
    LEFT JOIN BY_YEAR_LY csu_ly ON ts.mastercustomerid = csu_ly.mastercustomerid AND csu_ly.fiscalyear = t.fiscalyear;

	DROP TABLE IF EXISTS RPT."PASSPORT LOYALTY TIER";
    
	ALTER TABLE TEMP."PASSPORT LOYALTY TIER" RENAME TO RPT."PASSPORT LOYALTY TIER";

	RETURN ''Table RPT."PASSPORT LOYALTY TIER" created or replaced successfully.'';
END;
';
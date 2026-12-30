-- Validation of dbt marts against production RPT tables (read-only, XS warehouse).
-- Float columns are rounded to 4 decimals on both sides (float sums differ ~1e-13 between builds).
-- Columns are compared by POSITION, so legacy and dbt column names do not need to match.
-- Pass = row counts equal AND dbt_minus_prd = 0 AND prd_minus_dbt = 0.
-- Set enabled = FALSE to skip a pair. Edit dbt_filter / prd_filter to limit big tables (use a date slice).
-- Results are returned as one table; copy them into Outcomes.xlsx.

USE WAREHOUSE EDW_MARKETING_XS_WH;

CREATE OR REPLACE TEMP TABLE val_pairs (
  id INT, sp_name STRING, dbt_table STRING, prd_table STRING,
  dbt_filter STRING, prd_filter STRING, enabled BOOLEAN, note STRING);

INSERT INTO val_pairs VALUES
 (1 ,'Adhoc Customer'                  ,'DIM_CUSTOMER__JC'               ,'Adhoc Customer'                 ,NULL,NULL,TRUE ,'timing: SFMC opt-in changes hourly'),
 (2 ,'Adhoc Customer MW'               ,'DIM_CUSTOMER__MW'               ,'Adhoc_Customer_MW'              ,NULL,NULL,TRUE ,'timing: SFMC opt-in changes hourly'),
 (3 ,'Adhoc Transaction (Feb 2026)'    ,'FCT_TRANSACTION__JC'            ,'Adhoc_Transaction'              ,'TRANSACTION_DATE BETWEEN 20260201 AND 20260228','"Transaction Date" BETWEEN 20260201 AND 20260228',TRUE ,'float rounding'),
 (4 ,'Adhoc Transaction MW (Feb 2026)' ,'FCT_TRANSACTION__MW'            ,'Adhoc_Transaction_MW'           ,'TRANSACTION_DATE BETWEEN 20260201 AND 20260228','"Transaction Date" BETWEEN 20260201 AND 20260228',TRUE ,'verify date column name'),
 (5 ,'Customer - Snapshot Loyalty Tier','DIM_LOYALTY_TIER_SNAPSHOT'      ,'Customer - Snapshot_Loyalty_Tier',NULL,NULL,TRUE ,NULL),
 (6 ,'Date'                            ,'DIM_MARKETING_DATE'             ,'DATE'                           ,NULL,NULL,TRUE ,'dbt keeps full calendar: only prd_minus_dbt must be 0'),
 (7 ,'Dim Promo'                       ,'DIM_PROMO'                      ,'DIM PROMO'                      ,NULL,NULL,TRUE ,'dbt adds unknown member id 0; only prd_minus_dbt must be 0'),
 (8 ,'GA Channel'                      ,'DIM_GA_CHANNEL'                 ,'GA CHANNEL'                     ,NULL,NULL,TRUE ,'legacy keeps older combos; only prd_minus_dbt must be 0'),
 (9 ,'GA4 Session Item'                ,'FCT_GA4_SESSION_ITEM'           ,'fact GA4'                       ,NULL,NULL,FALSE,'HUGE: add date filter on both sides before enabling'),
 (10,'GA4 View Cart'                   ,'FCT_GA4_VIEW_CART'              ,'fact GA4 View Cart'             ,NULL,NULL,FALSE,'HUGE: add date filter on both sides before enabling'),
 (11,'GA4 Item Performance'            ,'FCT_GA4_ITEM_PERFORMANCE_DAILY' ,'Fact Agg - Item Performance'    ,NULL,NULL,FALSE,'add date filter before enabling'),
 (12,'GA4 Marketing Channel'           ,'FCT_GA4_MARKETING_CHANNEL_DAILY','Fact Agg - Marketing Channel'   ,NULL,NULL,FALSE,'add date filter before enabling'),
 (13,'Madewell Coupon Stats and Usage' ,'FCT_COUPON_USAGE__MW'           ,'MADEWELL COUPON STATS AND USAGE',NULL,NULL,TRUE ,NULL),
 (14,'Passport Coupon Stats and Usage' ,'FCT_COUPON_USAGE__JC'           ,'PASSPORT COUPON STATS AND USAGE',NULL,NULL,TRUE ,NULL),
 (15,'Madewell Loyalty Tier'           ,'FCT_TRANSACTION_LOYALTY_TIER__MW','MADEWELL LOYALTY TIER'         ,NULL,NULL,TRUE ,NULL),
 (16,'Passport Loyalty Tier'           ,'FCT_TRANSACTION_LOYALTY_TIER__JC','PASSPORT LOYALTY TIER'         ,NULL,NULL,TRUE ,NULL),
 (17,'MasterCustomer Id'               ,'DIM_MASTER_CUSTOMER_KEY'        ,'MASTERCUSTOMER_IDS'             ,NULL,NULL,TRUE ,'align keys first (important_checks.md section 1)'),
 (18,'MasterCustomer JC Snapshot Tier' ,'FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__JC','MASTERCUSTOMER_JC_SNAPSHOT_TIER',NULL,NULL,FALSE,'HUGE: add week filter before enabling'),
 (19,'MasterCustomer MW Snapshot Tier' ,'FCT_CUSTOMER_WEEKLY_LOYALTY_TIER__MW','MASTERCUSTOMER_SNAPSHOT_TIER',NULL,NULL,FALSE,'HUGE: add week filter before enabling'),
 (20,'Organization ADHOC'              ,'DIM_ORGANIZATION'               ,'Organization ADHOC'             ,NULL,NULL,TRUE ,NULL),
 (21,'Product'                         ,'DIM_MARKETING_PRODUCT'          ,'Adhoc Product'                  ,NULL,NULL,TRUE ,NULL),
 (22,'Transaction - Attributes'        ,'DIM_TRANSACTION_ATTRIBUTES'     ,'Transaction - Attributes  Adhoc',NULL,NULL,TRUE ,NULL),
 (23,'Transaction - Payment Method'    ,'DIM_TRANSACTION_PAYMENT_METHOD' ,'Transaction - Payment Method'   ,NULL,NULL,TRUE ,NULL),
 (24,'Transaction - Geography'         ,'DIM_TRANSACTION_GEOGRAPHY'      ,'Transaction - Geography Adhoc'  ,NULL,NULL,TRUE ,NULL),
 (25,'Transaction - JCC'               ,'DIM_TRANSACTION_JCCC'           ,'Transaction - JCC Adhoc'        ,NULL,NULL,TRUE ,NULL),
 (26,'Transaction - Loyalty'           ,'DIM_TRANSACTION_LOYALTY'        ,'Transaction - Loyalty Adhoc'    ,NULL,NULL,TRUE ,NULL),
 (27,'Transaction - Status Type Final' ,'DIM_TRANSACTION_STATUS_TYPE'    ,'Transaction - Status Type Final',NULL,NULL,TRUE ,'confirm mapping'),
 (28,'Transaction - Status Type All'   ,'DIM_TRANSACTION_STATUS_TYPE_ALL','Transaction - Status Type All'   ,NULL,NULL,TRUE ,NULL),
 (29,'Transaction - Status_Type'       ,'DIM_TRANSACTION_STATUS_TYPE_BRAND','Transaction - Status_Type'    ,NULL,NULL,TRUE ,'confirm mapping'),
 (30,'Madewell Customer'               ,'DIM_MADEWELL_CUSTOMER'          ,'MADEWELL CUSTOMER'              ,NULL,NULL,TRUE ,NULL),
 (31,'Passport Customer'               ,'DIM_PASSPORT_CUSTOMER'          ,'PASSPORT CUSTOMER'              ,NULL,NULL,TRUE ,'close date uses run date: may differ by run day'),
 (32,'Madewell Marketing Loyalty'      ,'FCT_MARKETING_LOYALTY__MW'      ,'MADEWELL MARKETING LOYALTY'     ,NULL,NULL,TRUE ,NULL),
 (33,'Passport Marketing Loyalty'      ,'FCT_MARKETING_LOYALTY__JC'      ,'PASSPORT MARKETING LOYALTY'     ,NULL,NULL,TRUE ,NULL);

CREATE OR REPLACE TEMP TABLE val_results (
  id INT, sp_name STRING, dbt_rows NUMBER, prd_rows NUMBER,
  dbt_minus_prd NUMBER, prd_minus_dbt NUMBER, status STRING, note STRING, run_at TIMESTAMP_LTZ);

EXECUTE IMMEDIATE $$
DECLARE
  c1 CURSOR FOR SELECT * FROM val_pairs WHERE enabled ORDER BY id;
BEGIN
  FOR r IN c1 DO
    LET v_id INT := r.id;
    LET v_dbt STRING := 'EDW_MARKETING.DBT_MARKETING."' || r.dbt_table || '"';
    LET v_prd STRING := 'EDW_MARKETING_PRD.RPT."' || r.prd_table || '"';
    LET v_df STRING := COALESCE(r.dbt_filter, 'TRUE');
    LET v_pf STRING := COALESCE(r.prd_filter, 'TRUE');
    LET v_dcols STRING;
    LET v_pcols STRING;
    LET v_dn INT;
    LET v_pn INT;
    BEGIN
      SELECT LISTAGG(IFF(data_type = 'FLOAT', 'ROUND("' || column_name || '",4)', '"' || column_name || '"'), ',') WITHIN GROUP (ORDER BY ordinal_position), COUNT(*)
        INTO :v_dcols, :v_dn
        FROM EDW_MARKETING.INFORMATION_SCHEMA.COLUMNS
        WHERE table_schema = 'DBT_MARKETING' AND table_name = :r.dbt_table;
      SELECT LISTAGG(IFF(data_type = 'FLOAT', 'ROUND("' || column_name || '",4)', '"' || column_name || '"'), ',') WITHIN GROUP (ORDER BY ordinal_position), COUNT(*)
        INTO :v_pcols, :v_pn
        FROM EDW_MARKETING_PRD.INFORMATION_SCHEMA.COLUMNS
        WHERE table_schema = 'RPT' AND table_name = :r.prd_table;
      IF (v_dn = 0 OR v_pn = 0) THEN
        INSERT INTO val_results SELECT :v_id, :r.sp_name, NULL, NULL, NULL, NULL, 'ERROR: table not found (dbt cols=' || :v_dn || ', prd cols=' || :v_pn || ')', :r.note, CURRENT_TIMESTAMP();
      ELSEIF (v_dn <> v_pn) THEN
        INSERT INTO val_results SELECT :v_id, :r.sp_name, NULL, NULL, NULL, NULL, 'COLUMN COUNT MISMATCH dbt=' || :v_dn || ' prd=' || :v_pn, :r.note, CURRENT_TIMESTAMP();
      ELSE
        LET v_dsel STRING := 'SELECT ' || v_dcols || ' FROM ' || v_dbt || ' WHERE ' || v_df;
        LET v_psel STRING := 'SELECT ' || v_pcols || ' FROM ' || v_prd || ' WHERE ' || v_pf;
        EXECUTE IMMEDIATE
          'INSERT INTO val_results SELECT ' || v_id || ', ''' || REPLACE(r.sp_name, '''', '''''') || ''', '
          || '(SELECT COUNT(*) FROM ' || v_dbt || ' WHERE ' || v_df || '), '
          || '(SELECT COUNT(*) FROM ' || v_prd || ' WHERE ' || v_pf || '), '
          || '(SELECT COUNT(*) FROM (' || v_dsel || ' EXCEPT ' || v_psel || ')), '
          || '(SELECT COUNT(*) FROM (' || v_psel || ' EXCEPT ' || v_dsel || ')), NULL, '
          || COALESCE('''' || REPLACE(r.note, '''', '''''') || '''', 'NULL') || ', CURRENT_TIMESTAMP()';
      END IF;
    EXCEPTION
      WHEN OTHER THEN
        INSERT INTO val_results SELECT :v_id, :r.sp_name, NULL, NULL, NULL, NULL, 'ERROR: ' || :SQLERRM, :r.note, CURRENT_TIMESTAMP();
    END;
  END FOR;
  UPDATE val_results SET status = IFF(dbt_rows = prd_rows AND dbt_minus_prd = 0 AND prd_minus_dbt = 0, 'PASS', 'CHECK') WHERE status IS NULL;
  RETURN 'done';
END;
$$;

SELECT id, sp_name, dbt_rows, prd_rows, dbt_minus_prd, prd_minus_dbt, status, note FROM val_results ORDER BY id;

-- If a pair says CHECK, find the differing columns (positional) with this template:
--   WITH dp AS (SELECT ARRAY_CONSTRUCT(*) a FROM (<dbt select> EXCEPT <prd select>)),
--        pd AS (SELECT ARRAY_CONSTRUCT(*) a FROM (<prd select> EXCEPT <dbt select>)),
--        j  AS (SELECT dp.a da, pd.a pa FROM dp JOIN pd ON dp.a[<key position - 1>]::string = pd.a[<key position - 1>]::string)
--   SELECT f.index+1 pos, COUNT(*) n FROM j, LATERAL FLATTEN(da) f
--   WHERE NOT EQUAL_NULL(f.value::string, pa[f.index]::string) GROUP BY 1 ORDER BY 2 DESC;

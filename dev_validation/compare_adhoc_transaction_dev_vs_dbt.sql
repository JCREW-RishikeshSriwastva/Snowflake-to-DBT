-- Adhoc_Transaction comparison: legacy logic built on dev (EDW_MARKETING.TEST."Adhoc_Transaction")
--   vs dbt model (EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC). Read-only; run each statement on its own.
-- Compared per Transaction ID (per-column hash / rounded sums), so row order does not matter.

USE ROLE EDW_MARKETING_READ_WRITE_ROLE;
USE WAREHOUSE MARKETING_DEV_S_WH;
USE DATABASE EDW_MARKETING;

-- 0) Freshness of both sides (should be built close together)
SELECT 'legacy-on-dev' side, row_count, last_altered FROM EDW_MARKETING.INFORMATION_SCHEMA.TABLES WHERE table_schema='TEST' AND table_name='Adhoc_Transaction'
UNION ALL
SELECT 'dbt', row_count, last_altered FROM EDW_MARKETING.INFORMATION_SCHEMA.TABLES WHERE table_schema ILIKE 'DBT_MARKETING' AND table_name='FCT_TRANSACTION__JC';

-- 1) Row and transaction counts (customer-only rows have a NULL Transaction ID)
SELECT 'legacy-on-dev' side, COUNT(*) rows_, COUNT(DISTINCT "Transaction ID") txns, COUNT_IF("Transaction ID" IS NULL) customer_only_rows, MIN("Transaction Date") min_dt, MAX("Transaction Date") max_dt FROM EDW_MARKETING.TEST."Adhoc_Transaction"
UNION ALL
SELECT 'dbt', COUNT(*), COUNT(DISTINCT transaction_id), COUNT_IF(transaction_id IS NULL), MIN(transaction_date), MAX(transaction_date) FROM EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC;

-- 2) Transactions present on one side only, by month
WITH l AS (SELECT DISTINCT "Transaction ID" tid, "Transaction Date" dt FROM EDW_MARKETING.TEST."Adhoc_Transaction" WHERE "Transaction ID" IS NOT NULL),
d AS (SELECT DISTINCT transaction_id tid, transaction_date dt FROM EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC WHERE transaction_id IS NOT NULL)
SELECT 'only in legacy' side, SUBSTR(l.dt::STRING,1,6) ym, COUNT(*) txns FROM l LEFT JOIN d ON l.tid=d.tid WHERE d.tid IS NULL GROUP BY 2
UNION ALL
SELECT 'only in dbt', SUBSTR(d.dt::STRING,1,6), COUNT(*) FROM d LEFT JOIN l ON l.tid=d.tid WHERE l.tid IS NULL GROUP BY 2
ORDER BY 1, 2;

-- 3) Per-column mismatches across transactions present on both sides
--    (mismatched_same_rowcount leaves out transactions whose row count differs)
WITH l AS (SELECT "Transaction ID" tid, COUNT(*) n, MIN("Transaction Date") dt, hash_agg("Promo Id") c1, hash_agg("Loyalty Key") c2, hash_agg("Organization ID") c3, hash_agg("Product ID") c4, hash_agg("Price Type") c5, hash_agg("Master Customer Key") c6, round(sum("Sale Revenue"),2) c7, round(sum("Other Revenue"),2) c8, round(sum("Discount"),2) c9, round(sum("Other Cost"),2) c10, round(sum("Shipping Cost"),2) c11, round(sum("Quantity"),2) c12, round(sum("Cost Basis"),2) c13, hash_agg("ISJCREW") c14, hash_agg("ISFACTORY") c15, round(sum("Loyalty Points Redeemed"),2) c16, round(sum("Loyalty Points Earned"),2) c17, round(sum("Shipping Revenue"),2) c18, round(sum("Promo Sale Revenue"),2) c19, round(sum("Promo Other Cost"),2) c20, round(sum("Promo Shipping Cost"),2) c21, round(sum("Promo Quantity"),2) c22, round(sum("Promo Cost Basis"),2) c23, hash_agg("Hash Key - Status Type") c24, hash_agg("Hash Key - Status Type Brand") c25, hash_agg("Hash Key - Status Type All") c26, hash_agg("Hash Key - JCC") c27, hash_agg("Hash Key - Loyalty") c28, hash_agg("Hash Key - Transaction Attributes") c29, hash_agg("Channel Key") c30, hash_agg("Hash Key - Loyalty Tier") c31, hash_agg("geo id") c32, hash_agg("channel id") c33, hash_agg("device id") c34, hash_agg("SESSION_FLAG") c35, hash_agg("Reward Flag") c36, hash_agg("Employee Status at Transaction") c37, hash_agg("BUYER_FLAG") c38, hash_agg("LOYALTYSIGNUPDATE") c39, hash_agg("MIN_LOYALTY_SIGNUP_DATE") c40, hash_agg("MAX_LOYALTY_SIGNUP_DATE") c41, hash_agg("C_LOYALTYFLAG") c42, hash_agg("Loyalty Signup Channel") c43, hash_agg("Channel Flag") c44, hash_agg("Email Capture Flag") c45, hash_agg("Hash Key - Payment") c46, hash_agg("Hash Key - Geography") c47, hash_agg("JCCC_CUSTOMER_FLAG") c48, hash_agg("JCCC_TENDER_FLAG") c49
  FROM EDW_MARKETING.TEST."Adhoc_Transaction" WHERE "Transaction ID" IS NOT NULL GROUP BY 1),
d AS (SELECT transaction_id tid, COUNT(*) n, hash_agg(PROMO_ID) c1, hash_agg(LOYALTY_KEY) c2, hash_agg(ORGANIZATION_ID) c3, hash_agg(PRODUCT_ID) c4, hash_agg(PRICE_TYPE) c5, hash_agg(MASTER_CUSTOMER_KEY) c6, round(sum(SALE_REVENUE),2) c7, round(sum(OTHER_REVENUE),2) c8, round(sum(DISCOUNT),2) c9, round(sum(OTHER_COST),2) c10, round(sum(SHIPPING_COST),2) c11, round(sum(QUANTITY),2) c12, round(sum(COST_BASIS),2) c13, hash_agg(IS_JCREW) c14, hash_agg(IS_FACTORY) c15, round(sum(LOYALTY_POINTS_REDEEMED),2) c16, round(sum(LOYALTY_POINTS_EARNED),2) c17, round(sum(SHIPPING_REVENUE),2) c18, round(sum(PROMO_SALE_REVENUE),2) c19, round(sum(PROMO_OTHER_COST),2) c20, round(sum(PROMO_SHIPPING_COST),2) c21, round(sum(PROMO_QUANTITY),2) c22, round(sum(PROMO_COST_BASIS),2) c23, hash_agg(HASH_KEY_STATUS_TYPE) c24, hash_agg(HASH_KEY_STATUS_TYPE_BRAND) c25, hash_agg(HASH_KEY_STATUS_TYPE_ALL) c26, hash_agg(HASH_KEY_JCC) c27, hash_agg(HASH_KEY_LOYALTY) c28, hash_agg(HASH_KEY_TRANSACTION_ATTRIBUTES) c29, hash_agg(CHANNEL_KEY) c30, hash_agg(HASH_KEY_LOYALTY_TIER) c31, hash_agg(GEO_ID) c32, hash_agg(CHANNEL_ID) c33, hash_agg(DEVICE_ID) c34, hash_agg(SESSION_FLAG) c35, hash_agg(REWARD_FLAG) c36, hash_agg(EMPLOYEE_STATUS_AT_TRANSACTION) c37, hash_agg(BUYER_FLAG) c38, hash_agg(LOYALTYSIGNUPDATE) c39, hash_agg(MIN_LOYALTY_SIGNUP_DATE) c40, hash_agg(MAX_LOYALTY_SIGNUP_DATE) c41, hash_agg(C_LOYALTYFLAG) c42, hash_agg(LOYALTY_SIGNUP_CHANNEL) c43, hash_agg(CHANNEL_FLAG) c44, hash_agg(EMAIL_CAPTURE_FLAG) c45, hash_agg(HASH_KEY_PAYMENT) c46, hash_agg(HASH_KEY_GEOGRAPHY) c47, hash_agg(JCCC_CUSTOMER_FLAG) c48, hash_agg(JCCC_TENDER_FLAG) c49
  FROM EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC WHERE transaction_id IS NOT NULL GROUP BY 1),
j AS (SELECT l.n, d.n d_n, l.dt, ARRAY_CONSTRUCT(not equal_null(l.c1, d.c1), not equal_null(l.c2, d.c2), not equal_null(l.c3, d.c3), not equal_null(l.c4, d.c4), not equal_null(l.c5, d.c5), not equal_null(l.c6, d.c6), not equal_null(l.c7, d.c7), not equal_null(l.c8, d.c8), not equal_null(l.c9, d.c9), not equal_null(l.c10, d.c10), not equal_null(l.c11, d.c11), not equal_null(l.c12, d.c12), not equal_null(l.c13, d.c13), not equal_null(l.c14, d.c14), not equal_null(l.c15, d.c15), not equal_null(l.c16, d.c16), not equal_null(l.c17, d.c17), not equal_null(l.c18, d.c18), not equal_null(l.c19, d.c19), not equal_null(l.c20, d.c20), not equal_null(l.c21, d.c21), not equal_null(l.c22, d.c22), not equal_null(l.c23, d.c23), not equal_null(l.c24, d.c24), not equal_null(l.c25, d.c25), not equal_null(l.c26, d.c26), not equal_null(l.c27, d.c27), not equal_null(l.c28, d.c28), not equal_null(l.c29, d.c29), not equal_null(l.c30, d.c30), not equal_null(l.c31, d.c31), not equal_null(l.c32, d.c32), not equal_null(l.c33, d.c33), not equal_null(l.c34, d.c34), not equal_null(l.c35, d.c35), not equal_null(l.c36, d.c36), not equal_null(l.c37, d.c37), not equal_null(l.c38, d.c38), not equal_null(l.c39, d.c39), not equal_null(l.c40, d.c40), not equal_null(l.c41, d.c41), not equal_null(l.c42, d.c42), not equal_null(l.c43, d.c43), not equal_null(l.c44, d.c44), not equal_null(l.c45, d.c45), not equal_null(l.c46, d.c46), not equal_null(l.c47, d.c47), not equal_null(l.c48, d.c48), not equal_null(l.c49, d.c49)) f FROM l JOIN d ON l.tid = d.tid),
names AS (SELECT index idx, value::STRING col FROM TABLE(FLATTEN(input => PARSE_JSON('["PROMO_ID","LOYALTY_KEY","ORGANIZATION_ID","PRODUCT_ID","PRICE_TYPE","MASTER_CUSTOMER_KEY","SALE_REVENUE","OTHER_REVENUE","DISCOUNT","OTHER_COST","SHIPPING_COST","QUANTITY","COST_BASIS","IS_JCREW","IS_FACTORY","LOYALTY_POINTS_REDEEMED","LOYALTY_POINTS_EARNED","SHIPPING_REVENUE","PROMO_SALE_REVENUE","PROMO_OTHER_COST","PROMO_SHIPPING_COST","PROMO_QUANTITY","PROMO_COST_BASIS","HASH_KEY_STATUS_TYPE","HASH_KEY_STATUS_TYPE_BRAND","HASH_KEY_STATUS_TYPE_ALL","HASH_KEY_JCC","HASH_KEY_LOYALTY","HASH_KEY_TRANSACTION_ATTRIBUTES","CHANNEL_KEY","HASH_KEY_LOYALTY_TIER","GEO_ID","CHANNEL_ID","DEVICE_ID","SESSION_FLAG","REWARD_FLAG","EMPLOYEE_STATUS_AT_TRANSACTION","BUYER_FLAG","LOYALTYSIGNUPDATE","MIN_LOYALTY_SIGNUP_DATE","MAX_LOYALTY_SIGNUP_DATE","C_LOYALTYFLAG","LOYALTY_SIGNUP_CHANNEL","CHANNEL_FLAG","EMAIL_CAPTURE_FLAG","HASH_KEY_PAYMENT","HASH_KEY_GEOGRAPHY","JCCC_CUSTOMER_FLAG","JCCC_TENDER_FLAG"]'))))
SELECT n.col, COUNT_IF(j.f[n.idx]::BOOLEAN) mismatched_txns,
  COUNT_IF(j.f[n.idx]::BOOLEAN AND j.n = j.d_n) mismatched_same_rowcount,
  MIN(IFF(j.f[n.idx]::BOOLEAN, j.dt, NULL)) first_dt, MAX(IFF(j.f[n.idx]::BOOLEAN, j.dt, NULL)) last_dt
FROM j, names n GROUP BY n.col, n.idx ORDER BY n.idx;

-- 4) Customer-only rows (NULL Transaction ID): counts and rows found on one side only
WITH l AS (SELECT "Master Customer Key" k, LOYALTYSIGNUPDATE sd, "Loyalty Signup Channel" ch, ISJCREW jc, ISFACTORY fa, "Email Capture Flag" em FROM EDW_MARKETING.TEST."Adhoc_Transaction" WHERE "Transaction ID" IS NULL),
d AS (SELECT master_customer_key k, loyaltysignupdate sd, loyalty_signup_channel ch, is_jcrew jc, is_factory fa, email_capture_flag em FROM EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC WHERE transaction_id IS NULL)
SELECT (SELECT COUNT(*) FROM l) legacy_rows, (SELECT COUNT(*) FROM d) dbt_rows,
 (SELECT COUNT(*) FROM (SELECT * FROM l MINUS SELECT * FROM d)) in_legacy_not_dbt,
 (SELECT COUNT(*) FROM (SELECT * FROM d MINUS SELECT * FROM l)) in_dbt_not_legacy;

-- 5) Sample mismatches for one column (swap the column pair to investigate any column from step 3)
WITH l AS (SELECT "Transaction ID" tid, MIN("Transaction Date") dt, MIN("Hash Key - Loyalty Tier") v FROM EDW_MARKETING.TEST."Adhoc_Transaction" WHERE "Transaction ID" IS NOT NULL GROUP BY 1),
d AS (SELECT transaction_id tid, MIN(hash_key_loyalty_tier) v FROM EDW_MARKETING.DBT_MARKETING.FCT_TRANSACTION__JC WHERE transaction_id IS NOT NULL GROUP BY 1)
SELECT l.tid, l.dt, l.v legacy_value, d.v dbt_value FROM l JOIN d ON l.tid=d.tid WHERE NOT EQUAL_NULL(l.v, d.v) ORDER BY l.dt DESC LIMIT 50;

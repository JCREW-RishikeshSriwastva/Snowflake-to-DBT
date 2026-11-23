WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('cdp_original_jc', 'productsummary'), quote_identifiers=false) }}
    FROM {{ source('cdp_original_jc', 'productsummary') }}
),

renamed AS (
SELECT

--identifiers
  SOURCEPRODUCTNUMBER AS product_id,  
  PARENTPRODUCTID AS parent_product_id,
  NAME AS name,
  upper(DESCRIPTION) AS description,

  --prices
  LISTPRICE AS list_price,
  SALEPRICE AS sale_price,

  --transaction figures
  FIRSTTRANSACTIONDATE AS first_transaction_date,
  LASTTRANSACTIONDATE AS last_transaction_date,
  TOTALTRANSACTIONCOUNT AS total_transaction_count,  
  TOTALTRANSACTIONCOUNT_LAST30DAYS AS total_transaction_count_last_30_days,
  TOTALTRANSACTIONCOUNT_LAST12MONTHS AS total_transaction_count_last_12_months,
  TOTALTRANSACTIONCOUNT_LAST13_24MONTHS AS total_transaction_count_last_13_24_months,

  --sales figures
  TOTALREVENUE AS total_revenue,
  TOTALREVENUE_LAST12MONTHS AS total_revenue_last_12_months,
  TOTALREVENUE_13_24MONTHS AS total_revenue_13_24_months,
  TOTALREVENUEDECILE_LAST12MONTHS AS total_revenue_decile_last_12_months,
  TOTALREVENUEDECILE_13_24MONTHS AS total_revenue_decile_13_24_months,
  QUANTITYSOLD AS quantity_sold,
  QUANTITYSOLD_LAST12MONTHS AS quantity_sold_last_12_months,
  QUANTITYSOLD_13_24MONTHS AS quantity_sold_13_24_months,

--other details
  BRANDNAME AS brand,
  SOURCEBRANDNUMBER as brand_id,
  SIZE AS size,
  c_extendedsize as extended_size,
  COLOR AS color,
  WEIGHT AS weight,
  C_COLORDESCRIPTION AS color_description,
  C_SILHOUETTE AS silhouette,
  C_PATTERN AS pattern,
  C_CUSTOMER AS customer,
  C_LABEL AS label,
  C_UPCCODE AS upc_code,
  producturl AS product_url,
  imageurl AS image_url,
  
  C_OCCASION AS occasion,
  C_MARKETPLACEFLAG AS marketplace_flag,
  rowcreated AS row_created,
  rowmodified AS row_modified
  
FROM source
)

SELECT
    *
FROM renamed
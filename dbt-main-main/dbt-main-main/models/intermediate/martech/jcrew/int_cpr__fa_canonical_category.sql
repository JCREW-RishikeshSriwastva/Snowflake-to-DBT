{{
    config(
        materialized='table',
        unique_key='STYLE'
    )
}}

WITH base AS (
    
    SELECT
        ccs1.style,
        ccs1.CANONICAL_CATEGORY_ID,
        ccs1.CATEGORY_ID AS PDP_CATEGORY_ID,
        ccs1.REFINED_CATEGORY_ID as REFINED_PDP_CATEGORY_ID,
        SPLIT(ccs1.CANONICAL_CATEGORY_ID, '|') AS canonical_parts,
        SPLIT(ccs1.CATEGORY_ID, '|') AS cat_parts,
        ARRAY_SIZE(SPLIT(ccs1.CANONICAL_CATEGORY_ID, '|')) AS canonical_count,
        ARRAY_SIZE(SPLIT(ccs1.CATEGORY_ID, '|')) AS cat_count,
        BC_CAT, BC_SUBCAT,
        CASE WHEN N_ITEMS > 1 AND ccs1.CATEGORY_ID = cs1.CANONICAL_CATEGORY_ID THEN 'Y' ELSE 'N' END AS FILTER_OUT
    FROM {{ ref('int_cpr__fa_canonical_cat_style') }} ccs1
    INNER JOIN (
        SELECT STYLE, CANONICAL_CATEGORY_ID
                    , count(STYLE, CANONICAL_CATEGORY_ID)  AS N_ITEMS
        FROM {{ ref('int_cpr__fa_canonical_cat_style') }}
        GROUP BY ALL
    ) cs1
    ON ccs1.STYLE = cs1.STYLE
),
filtered AS (
    SELECT *
    FROM base
    WHERE canonical_count >= 2 AND cat_count >= 2 AND FILTER_OUT = 'N'
),
cat_enrichment AS (
    SELECT
        f.*,
        tn.label AS cat_desc_init,
        tn.link AS cat_url_direct,

    FROM filtered f
    LEFT JOIN {{ ref('stg_sfcc__fa_category_top_only')}} tn
        ON f.CANONICAL_CATEGORY_ID = tn.id
),
cat_parsed AS (
    SELECT
        *,
        CASE
            WHEN cat_desc_init IS NOT NULL THEN cat_desc_init
            ELSE INITCAP(REPLACE(SPLIT_PART(CANONICAL_CATEGORY_ID, '|', canonical_count), '-', ' '))
        END AS cat_desc,
    FROM cat_enrichment
),
cat_urls AS (

    SELECT
        cp.*,
        COALESCE(
            t1.link,
            t2.link
        ) AS cat_url_final
        ,SUBSTRING(cp.REFINED_PDP_CATEGORY_ID, 1, LENGTH(cp.REFINED_PDP_CATEGORY_ID) - CHARINDEX('|', REVERSE(cp.REFINED_PDP_CATEGORY_ID))) AS PARENT_CAT_SEARCH
    FROM cat_parsed cp
    LEFT JOIN {{ ref('stg_sfcc__fa_category_top_only') }}  t1
        ON cp.REFINED_PDP_CATEGORY_ID = t1.id
    LEFT JOIN {{ ref('stg_sfcc__fa_category_top_only') }}  t2
        ON cp.REFINED_PDP_CATEGORY_ID IS NOT NULL
        AND t2.id = PARENT_CAT_SEARCH
),
final_links AS (
    SELECT
        PARENT_CAT_SEARCH,
        c1.STYLE,
        CAT_DESC,
        SUBSTRING(CAT_URL_FINAL, 2) AS TRIMMED_URL,  -- remove leading slash
        CASE WHEN PDP_CATEGORY_ID = CANONICAL_CATEGORY_ID THEN 'Y' ELSE 'N' END AS PDP_CANONICAL_CATS_MATCH,
        d1.NUM_S,
        PDP_CATEGORY_ID,
        CANONICAL_CATEGORY_ID

    FROM CAT_URLS c1
    INNER JOIN (
        SELECT STYLE, count(STYLE) as NUM_S
        FROM CAT_URLS
        GROUP BY STYLE
    ) d1
    ON c1.STYLE = d1.STYLE
    WHERE ((NUM_S=1)
    OR (PDP_CANONICAL_CATS_MATCH = 'N' AND NUM_S>1))
    AND CAT_URL_FINAL IS NOT NULL

    -- if pdp_category_id matches canonical_cat_id and only 1 record per style, gonna keep
    -- or if pdp_category_id does not match canonical_cat_id and more then 1 record per style, gonna keep
    
)
, int_links as (
    SELECT STYLE
                ,MAX(CASE WHEN R_NUM=1 THEN TRIMMED_URL END) AS CATEGORY
                , MAX(CASE WHEN R_NUM=2 THEN TRIMMED_URL END) AS CATEGORY2
                , MAX(CASE WHEN R_NUM=3 THEN TRIMMED_URL END) AS CATEGORY3
        FROM (
            select STYLE, CAT_DESC, TRIMMED_URL
                ,ROW_NUMBER() OVER (PARTITION BY STYLE ORDER BY TRIMMED_URL ASC) as R_NUM
            from (
                SELECT distinct 
                    STYLE, CAT_DESC, TRIMMED_URL 
                FROM final_links
            )
        )
        GROUP BY STYLE
    
)
, contains_new_arrivals as (
    SELECT STYLE
        ,PDP_CATEGORY_ID
        ,CASE WHEN CONTAINS(PDP_CATEGORY_ID, 'new-arrivals') = true then 'Y' ELSE 'N' END AS IS_NEW_ARRIVAL --- This needs to be separate
    FROM base
    WHERE IS_NEW_ARRIVAL = 'Y'
)

select DISTINCT b1.STYLE, b1.BC_CAT, b1.BC_SUBCAT
        , il1.CATEGORY, il1.CATEGORY2, il1.CATEGORY3
        , cna1.IS_NEW_ARRIVAL
FROM base b1
LEFT OUTER JOIN int_links il1
ON b1.STYLE = il1.STYLE
LEFT OUTER JOIN contains_new_arrivals cna1
on b1.STYLE = cna1.STYLE

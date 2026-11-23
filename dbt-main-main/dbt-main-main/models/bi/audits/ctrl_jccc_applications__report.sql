{% set legacy_query %}
SELECT
        -- original code commented
        -- A.CALDAY,
        -- L.LOCATION_KEY AS "Trans Store",
        -- COALESCE(S."Home Store Location Key", L.LOCATION_KEY) AS "Home Store",
        -- RT_SALESNO,
        -- SUM(ZCDR_NQC) AS "JCC # OF Apps",

        -- for comparison purposes BEGIN
        DATE(A.CALDAY, 'YYYYMMDD') AS calendar,
        A.PLANT AS trans,
        COALESCE(S."Home Store", trans) AS home,
        A.RT_SALESNO AS associate,
        SUM(ZCDR_NQC) AS number,
        {{ dbt_utils.generate_surrogate_key(
            ['calendar',
            'trans',
            'associate']) }} AS record_hash
        -- END

    FROM EDW.ANALYTICS.T_ALLIANCE A

-- original code commented
--    LEFT OUTER JOIN DATA.DIM_LOCATION L
--   ON A.PLANT = L.STORE_NUM
--   AND A.DISTR_CHAN = L.DISTR_CHNL_ID
--   LEFT OUTER JOIN RPT."Store Associates" S

-- improvement:
LEFT JOIN EDWPRD.RPT."Store Associates" S

  ON A.RT_SALESNO = S."SAP #"
 WHERE RT_POSPROC = 'ZNQC'
 and calday > '20230000'

--  GROUP BY 1,2,3,4
-- to make grouping universal
GROUP BY ALL

 union all 

 select 
-- original code commented
--  application_date::string as calday, 
--  L.LOCATION_KEY AS "Trans Store", 
--  case when a.associate_number = '0' then l.location_key 
--  else coalesce(s."Home Store Location Key", l.location_key)
--  end 
--  as "Home Store", 
--  case when associate_number = '0' then '00000000'
--  else concat('00', associate_number) end as RT_SALESNO, 
--  SUM(APPLICATION_ENTERED) AS "JCC # OF Apps"

        -- for comparison purposes BEGIN
        DATE(application_date, 'YYYYMMDD') AS calendar,
        A.STORE_NUMBER AS trans,
        CASE 
            WHEN a.associate_number = '0' THEN trans
            ELSE COALESCE(s."Home Store"::TEXT, trans)
        END AS home,
        CASE 
            WHEN a.associate_number = '0' THEN '00000000'
            ELSE '00' || a.associate_number
        END AS associate, 
        SUM(APPLICATION_ENTERED) AS number,
        {{ dbt_utils.generate_surrogate_key(
            ['calendar',
            'trans',
            'associate']) }} AS record_hash
        -- END

 from "LOYALTY"."JCCC_PRD"."PRD_JCCC_STORE_OPS" A
--  LEFT OUTER JOIN DATA.DIM_LOCATION L
--   ON A.STORE_NUMBER::string = L.STORE_NUM::string
--   AND L.DISTR_CHNL_ID IN ('R3', 'F4', 'R6')
-- LEFT OUTER JOIN RPT."Store Associates" S

-- improvement:
LEFT JOIN EDWPRD.RPT."Store Associates" S

  ON concat('00', A.associate_number) = S."SAP #"
  group by all
  
{% endset %}

{% set new_query %}
	SELECT
    	CALDAY AS calendar,
        "Trans Store" AS trans,
        "Home Store" AS home,
        "RT_SALESNO" AS associate,
    	"JCC # OF Apps" AS number,                    
        {{ dbt_utils.generate_surrogate_key(
            ['calendar',
            'trans',
            'associate']) }} AS record_hash
	FROM {{ ref('jccc_applications__report') }}
    GROUP BY ALL
{% endset %}

{{

    audit_helper.compare_queries(
        a_query=legacy_query,
        b_query=new_query,
        primary_key = "record_hash",
        summarize = true
    )

}}
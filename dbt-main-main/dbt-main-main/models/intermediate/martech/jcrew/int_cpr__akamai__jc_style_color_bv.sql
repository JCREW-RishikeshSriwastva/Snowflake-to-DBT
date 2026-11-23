{{
    config(
        materialized='table',
    )
}}

WITH source_akami_style_color as (
    SELECT  
            split(STYLE_COLOR, '_') AS SC_SPLIT
            ,SC_SPLIT[0]::varchar AS AKAMI_STYLE
            ,SC_SPLIT[1]::varchar AS AKAMI_COLOR
            ,IS_DEFAULT
            ,IFF(EIEC IS NOT NULL AND EIEC != '', TRUE, FALSE) AS HAS_EIEC
            ,EIEC
            ,CASE WHEN IS_DEFAULT = 'Y' THEN 1 ELSE 0 END AS HAS_DEFAULT_CC
            ,CASE WHEN HAS_DEFAULT_CC = 1 AND NOT HAS_EIEC THEN 1 ELSE 0 END AS DEFAULT_EIEC_EMPTY
            -- ,'https://www.jcrew.com/s7-img-facade/' || EIEC || '?wid=416' AS IMAGE_LINK
            -- ,'<ImageUrl>' || IMAGE_LINK || '</ImageUrl>' AS IMAGE_URL
            -- ,'<ExternalId>' || AKAMI_STYLE || '</ExternalId>' AS STYLE_SUPPLEMENTAL_EXTERNAL_XML
    FROM {{ ref('int_cpr__akamai__jc_style_color') }}

)
, base AS (
  SELECT
    *,
    MAX(IFF(IS_DEFAULT = 'Y' AND TRIM(EIEC) <> '', EIEC, NULL)) OVER (PARTITION BY AKAMI_STYLE) AS default_eiec
  FROM source_akami_style_color
), with_fallback AS (
    SELECT
        *,
        FIRST_VALUE(
        IFF(
            default_eiec IS NULL          -- only if no valid default for the style
            AND IS_DEFAULT <> 'Y',         -- ignore the default row entirely
            EIEC,
            NULL
        )
        ) IGNORE NULLS
        OVER (
            PARTITION BY AKAMI_STYLE
            ORDER BY AKAMI_COLOR DESC     -- “alphabetically last” color first
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) AS fallback_eiec
    FROM base
), final_calc AS (
    SELECT
        *,
        COALESCE(default_eiec, fallback_eiec) AS final_eiec
    FROM with_fallback
)

SELECT
    AKAMI_STYLE,
    FINAL_EIEC,
    'https://www.jcrew.com/s7-img-facade/' || COALESCE(final_eiec,'') || '?wid=416' AS IMAGE_LINK,
    '<ImageUrl>' || IMAGE_LINK || '</ImageUrl>' AS IMAGE_URL,
    '<ExternalId>' || AKAMI_STYLE || '</ExternalId>' AS STYLE_SUPPLEMENTAL_EXTERNAL_XML
FROM (
    SELECT
        *,
        ROW_NUMBER() OVER (PARTITION BY AKAMI_STYLE ORDER BY final_eiec) AS rn
    FROM final_calc
)
WHERE rn = 1

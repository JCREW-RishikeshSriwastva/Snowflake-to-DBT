CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_ADHOC_PRODUCT()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN
    CREATE OR REPLACE TABLE RPT."Adhoc Product" AS
    WITH cte AS (
        SELECT DISTINCT
            material_id,
            division_name,
            style_id,
            is_missing_in_cdp
        FROM prod_datastore.ga4.dim_item_jc
        where material_id like ''%''||style_id||''%''
    )
    SELECT DISTINCT
        coalesce(c_productsummary.PARENTPRODUCTID, style_id) AS "Parent Product Id",
        c_productsummary.C_CONSTRUCTION AS "Construction",
        c_productsummary.C_LABEL AS "Label",
        CASE WHEN c_productsummary.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END AS "Marketplace Flag",
        c_productsummary.C_MERCHFIT AS "Merchandise Fit",
        c_productsummary.C_OCCASION AS "Occasion",
        c_productsummary.C_PATTERN AS "Pattern",
        c_productsummary.C_PRICEPOSITION AS "Price Position",
        CASE
            WHEN c_productsummary.BRANDNAME = ''JCREW'' THEN ''J.Crew''
            WHEN c_productsummary.BRANDNAME = ''FACTORY'' THEN ''Factory''
        END AS "Brand",
       CASE
           WHEN c_productsummary.BRANDNAME = ''JCREW'' THEN 1
           WHEN c_productsummary.BRANDNAME = ''FACTORY'' THEN 2
    END AS "Brand Sort",
        c_productsummary.DESCRIPTION AS "Product Style",
        concat(coalesce(c_productsummary.PARENTPRODUCTID, style_id), '' - '', c_productsummary.DESCRIPTION) AS "Style ID - Name",
        c_productsummary.C_SUSTAINABILITY AS "Sustainability",
        c_productsummary.color AS "Color ID",
        c_productsummary.imageurl AS "Style Image",
        pcs.level1name AS "Level 1",
        pcs.level2name AS "Level 2",
        pcs.level3name AS "Level 3",
        pcs.level4name AS "Level 4",
        pcs.level5name AS "Level 5",
     ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR(coalesce(c_productsummary.PARENTPRODUCTID, style_id)), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_CONSTRUCTION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_LABEL), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(
                CASE 
                    WHEN c_productsummary.c_marketplaceFlag = ''T'' 
                    THEN ''Yes'' 
                    ELSE ''No'' 
                END
            ), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_MERCHFIT), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_OCCASION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_PATTERN), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_PRICEPOSITION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.BRANDNAME), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.DESCRIPTION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_SUSTAINABILITY), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.COLOR), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.IMAGEURL), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level1name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level2name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level3name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level4name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level5name), '''')
        ))) AS "ID"
    FROM cdp_jc.public.productsummary c_productsummary
    LEFT JOIN cte AS ct ON c_productsummary.id = ct.material_id
    LEFT JOIN cdp_jc.public.PRODUCTCATEGORYXREF px ON px.productid = c_productsummary.id
    LEFT JOIN cdp_jc.public.productcategorysummary pcs ON pcs.Id = px.PRODUCTCATEGORYID

    UNION

    SELECT DISTINCT
        coalesce(c_productsummary.PARENTPRODUCTID, style_id) AS "Parent Product Id",
        c_productsummary.C_CONSTRUCTION AS "Construction",
        c_productsummary.C_LABEL AS "Label",
        CASE WHEN c_productsummary.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END AS "Marketplace Flag",
        c_productsummary.C_MERCHFIT AS "Merchandise Fit",
        c_productsummary.C_OCCASION AS "Occasion",
        c_productsummary.C_PATTERN AS "Pattern",
        c_productsummary.C_PRICEPOSITION AS "Price Position",
        CASE
            WHEN c_productsummary.BRANDNAME = ''JCREW'' THEN ''J.Crew''
            WHEN c_productsummary.BRANDNAME = ''FACTORY'' THEN ''Factory''
        END AS "Brand",
        CASE
         WHEN c_productsummary.BRANDNAME = ''JCREW'' THEN 1
         WHEN c_productsummary.BRANDNAME = ''FACTORY'' THEN 2
         END AS "Brand Sort",
        c_productsummary.DESCRIPTION AS "Product Style",
        concat(coalesce(c_productsummary.PARENTPRODUCTID, style_id), '' - '', c_productsummary.DESCRIPTION) AS "Style ID - Name",
        c_productsummary.C_SUSTAINABILITY AS "Sustainability",
        c_productsummary.color AS "Color ID",
        c_productsummary.imageurl AS "Style Image",
        pcs.level1name AS "Level 1",
        pcs.level2name AS "Level 2",
        pcs.level3name AS "Level 3",
        pcs.level4name AS "Level 4",
        pcs.level5name AS "Level 5",
        ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR(coalesce(c_productsummary.PARENTPRODUCTID, style_id)), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_CONSTRUCTION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_LABEL), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(CASE WHEN c_productsummary.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_MERCHFIT), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_OCCASION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_PATTERN), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_PRICEPOSITION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.BRANDNAME), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.DESCRIPTION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_SUSTAINABILITY), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.COLOR), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.IMAGEURL), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level1name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level2name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level3name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level4name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(pcs.level5name), '''')
        ))) AS "ID"
    FROM cte ct
    LEFT JOIN cdp_jc.public.productsummary c_productsummary ON c_productsummary.id = ct.material_id
    LEFT JOIN cdp_jc.public.PRODUCTCATEGORYXREF px ON px.productid = c_productsummary.id
    LEFT JOIN cdp_jc.public.productcategorysummary pcs ON pcs.Id = px.PRODUCTCATEGORYID
    WHERE is_missing_in_cdp = true

    UNION

    SELECT DISTINCT
        c_productsummary.PARENTPRODUCTID AS "Parent Product Id",
        c_productsummary.C_CONSTRUCTION AS "Construction",
        c_productsummary.C_LABEL AS "Label",
        (CASE WHEN c_productsummary.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END) AS "Marketplace Flag",
        c_productsummary.C_MERCHFIT AS "Merchandise Fit",
        c_productsummary.C_OCCASION AS "Occasion",
        c_productsummary.C_PATTERN AS "Pattern",
        c_productsummary.C_PRICEPOSITION AS "Price Position",
        case when c_productsummary.BRANDNAME = ''MADEWELL'' then ''Madewell'' end AS "Brand",
        CASE WHEN c_productsummary.BRANDNAME = ''MADEWELL'' THEN 3 END AS "Brand Sort",
        c_productsummary.DESCRIPTION AS "Product Style",
        concat(c_productsummary.PARENTPRODUCTID, '' - '', c_productsummary.DESCRIPTION) AS "Style ID - Name",
        c_productsummary.C_SUSTAINABILITY AS "Sustainability",
        c_productsummary.color AS "Color ID",
        c_productsummary.imageurl AS "Style Image",
        c_productcategorysummary.LEVEL1NAME AS "Level 1",
        c_productcategorysummary.LEVEL2NAME AS "Level 2",
        c_productcategorysummary.LEVEL3NAME AS "Level 3",
        c_productcategorysummary.LEVEL4NAME AS "Level 4",
        c_productcategorysummary.LEVEL5NAME AS "Level 5",
        ABS(TO_NUMBER(HASH(
            IFNULL(TO_VARCHAR(c_productsummary.PARENTPRODUCTID), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_CONSTRUCTION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_LABEL), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(CASE WHEN c_productsummary.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_MERCHFIT), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_OCCASION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_PATTERN), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_PRICEPOSITION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.BRANDNAME), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.DESCRIPTION), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.C_SUSTAINABILITY), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.COLOR), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productsummary.IMAGEURL), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productcategorysummary.level1name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productcategorysummary.level2name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productcategorysummary.level3name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productcategorysummary.level4name), '''') || ''|'' ||
            IFNULL(TO_VARCHAR(c_productcategorysummary.level5name), '''')
        ))) AS "ID"
    FROM CDP.PUBLIC.PRODUCTSUMMARY AS c_productsummary
    LEFT JOIN CDP.PUBLIC.PRODUCTCATEGORYXREF AS c_productcategoryxref
        ON c_productsummary.ID = c_productcategoryxref.PRODUCTID
    LEFT JOIN CDP.PUBLIC.PRODUCTCATEGORYSUMMARY AS c_productcategorysummary
        ON c_productcategoryxref.PRODUCTCATEGORYID = c_productcategorysummary.ID;

    RETURN ''Table RPT."Product Final" created successfully.'';
END;
';

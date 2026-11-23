CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_PRODUCT_ADHOC()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
Create or replace table rpt."Product" AS
with cte as
(
    select distinct
    material_id,
    division_name,
    style_id,
    is_missing_in_cdp
    from
    prod_datastore.ga4.dim_item_jc
    where material_id like ''%''||style_id||''%''
)
SELECT distinct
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
    c_productsummary.DESCRIPTION AS "Product Style",
    concat(coalesce(c_productsummary.PARENTPRODUCTID, style_id),'' - '', c_productsummary.DESCRIPTION) as "Style ID - Name",
    c_productsummary.C_SUSTAINABILITY AS "Sustainability",
    c_productsummary.color as "Color ID",
    c_productsummary.imageurl as "Style Image",
    pcs.level1name as "Level 1",
    pcs.level2name as "Level 2",
    pcs.level3name as "Level 3",
    pcs.level4name as "Level 4",
    pcs.level5name as "Level 5",
    ABS(TO_NUMBER(HASH(
        IFNULL(TO_VARCHAR(coalesce(c_productsummary.PARENTPRODUCTID, style_id)), '''') || ''|'' ||
        IFNULL(TO_VARCHAR(c_productsummary.C_CONSTRUCTION), '''') || ''|'' ||
        IFNULL(TO_VARCHAR(c_productsummary.C_LABEL), '''') || ''|'' ||
        IFNULL(TO_VARCHAR(
            CASE WHEN c_productsummary.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END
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
FROM 
cdp_jc.public.productsummary c_productsummary
left join cte as ct on c_productsummary.id = ct.material_id
left join cdp_jc.public.PRODUCTCATEGORYXREF px ON px.productid = c_productsummary.id
left join cdp_jc.public.productcategorysummary pcs ON pcs.Id = px.PRODUCTCATEGORYID

union

SELECT distinct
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
    c_productsummary.DESCRIPTION AS "Product Style",
    concat(coalesce(c_productsummary.PARENTPRODUCTID, style_id),'' - '', c_productsummary.DESCRIPTION) as "Style ID - Name",
    c_productsummary.C_SUSTAINABILITY AS "Sustainability",
    c_productsummary.color as "Color ID",
    c_productsummary.imageurl as "Style Image",
    pcs.level1name as "Level 1",
    pcs.level2name as "Level 2",
    pcs.level3name as "Level 3",
    pcs.level4name as "Level 4",
    pcs.level5name as "Level 5",
    ABS(TO_NUMBER(HASH(
        IFNULL(TO_VARCHAR(coalesce(c_productsummary.PARENTPRODUCTID, style_id)), '''') || ''|'' ||
        IFNULL(TO_VARCHAR(c_productsummary.C_CONSTRUCTION), '''') || ''|'' ||
        IFNULL(TO_VARCHAR(c_productsummary.C_LABEL), '''') || ''|'' ||
        IFNULL(TO_VARCHAR(
            CASE WHEN c_productsummary.c_marketplaceFlag = ''T'' THEN ''Yes'' ELSE ''No'' END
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
FROM 
cte ct
left join cdp_jc.public.productsummary c_productsummary on c_productsummary.id = ct.material_id
left join cdp_jc.public.PRODUCTCATEGORYXREF px ON px.productid = c_productsummary.id
left join cdp_jc.public.productcategorysummary pcs ON pcs.Id = px.PRODUCTCATEGORYID
where is_missing_in_cdp = true;
';
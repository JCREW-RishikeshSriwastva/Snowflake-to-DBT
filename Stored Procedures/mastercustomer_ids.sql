CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_MASTERCUSTOMER_IDS()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE
    v_max_id INT;
BEGIN
 
    CREATE TABLE IF NOT EXISTS rpt.mastercustomer_ids (
        mastercustomerid VARCHAR,
        "Source" INT,
        "Customer Id" INT
    );
 
    -- Initial Load
    IF ((SELECT COUNT(*) FROM rpt.mastercustomer_ids) = 0) THEN
 
        INSERT INTO rpt.mastercustomer_ids
        SELECT
            mastercustomerid,
            "Source",
            DENSE_RANK() OVER (
                ORDER BY mastercustomerid, "Source"
            ) AS "Customer Id"
        FROM (
            SELECT mastercustomerid, 1 AS "Source"
            FROM cdp.public.customersummary
 
            UNION
 
            SELECT mastercustomerid, 2 AS "Source"
            FROM cdp_jc.public.customersummary
        ) cte;
 
        RETURN ''Initial Load Completed'';
 
    END IF;
 
    -- Get Current Max Id
    SELECT COALESCE(MAX("Customer Id"),0)
    INTO :v_max_id
    FROM rpt.mastercustomer_ids;
 
    -- Incremental Load
    INSERT INTO rpt.mastercustomer_ids
    SELECT
        mastercustomerid,
        "Source",
        :v_max_id +
        DENSE_RANK() OVER (
            ORDER BY mastercustomerid, "Source"
        ) AS "Customer Id"
    FROM (
        SELECT mastercustomerid, 1 AS "Source"
        FROM cdp.public.customersummary
 
        UNION
 
        SELECT mastercustomerid, 2 AS "Source"
        FROM cdp_jc.public.customersummary
    ) src
    WHERE NOT EXISTS (
        SELECT 1
        FROM rpt.mastercustomer_ids tgt
        WHERE tgt.mastercustomerid = src.mastercustomerid
        AND tgt."Source" = src."Source"
    );
 
    RETURN ''Incremental Refresh Completed'';
 
END;
';
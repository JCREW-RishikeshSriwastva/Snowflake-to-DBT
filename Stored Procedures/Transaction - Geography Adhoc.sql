CREATE OR REPLACE PROCEDURE EDW_MARKETING_PRD.XFRM.USP_POPULATE_TRANSACTION_GEOGRAPHY_ADHOC()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
BEGIN
    CREATE OR REPLACE TABLE rpt."Transaction - Geography Adhoc" AS
    with cte as
    (
        select
                DISTINCT
                l2.dma AS "DMA",
                CASE WHEN a2.country = ''US'' THEN a2.zip   ELSE NULL END AS "Zip",
                CASE WHEN a2.country = ''US'' THEN a2.state ELSE NULL END AS "State",
                a2.country AS "Country",
                ''Digital'' as Channel
        from
        cdp_jc.public.address a2
        join ds_dev.joan.zip_dma_cell l2
            ON (CASE WHEN a2.country = ''US'' THEN a2.zip ELSE NULL END) = l2.zip
        union
        select
                DISTINCT
                l2.dma AS "DMA",
                CASE WHEN a2.country = ''US'' THEN a2.zip   ELSE NULL END AS "Zip",
                CASE WHEN a2.country = ''US'' THEN a2.state ELSE NULL END AS "State",
                a2.country AS "Country",
                ''Digital'' as Channel
        from
        cdp.public.address a2
        join ds_dev.joan.zip_dma_cell l2
            ON (CASE WHEN a2.country = ''US'' THEN a2.zip ELSE NULL END) = l2.zip
    
        union
        
        select
            distinct
            l2.dma as "DMA",
            l2.zip as "Zip",
            os.state as "State",
            os.country as "Country",
            ''Physical'' as Channel
            from
            ds_dev.joan.zip_dma_cell l2
            join cdp_jc.public.organizationsummary os on l2.zip = os.zip and type = ''Physical''
    
        union
        
        select
            distinct
            l2.dma as "DMA",
            l2.zip as "Zip",
            os.state as "State",
            os.country as "Country",
            ''Physical'' as Channel
            from
            ds_dev.joan.zip_dma_cell l2
            join cdp.public.organizationsummary os on l2.zip = os.zip and type = ''Physical''
    
        union
        select
            null,
            null,
            null,
            null,
    
            null
    )
    select *exclude(Channel),
    ABS(
        TO_NUMBER(
            HASH(
                IFNULL(
                    "Zip",
                    ''''
                )
            )
        )
    ) AS ID
    from cte qualify row_number() over(partition by "Zip" order by Channel desc) = 1;

    RETURN ''Transaction - Geography Adhoc table refreshed successfully!'';

END;
';
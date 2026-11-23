{{
    config(
        enabled = false
    )
}}

{% set old_cust_tran %}

    WITH store_map AS (
        SELECT
                o."Location Key",
                o."Date Key",
                o."Email Capture Trans",
                o."Total Trans",
                d.store_num
        FROM EDWPRD.RPT."Cust Tran" AS o
        LEFT JOIN edwprd.data.dim_location AS d
            ON o."Location Key" = d.LOCATION_KEY
        )
    SELECT
        store_num as "Location Key",
        "Date Key",
        "Total Trans" as "Total Transaction",
        "Email Capture Trans" as "Email Capture Transaction"
    FROM store_map
      
{% endset %}

{% set new_cust_tran %}
    SELECT
        "Location Key",
        "Date Key",
        "Total Transaction",
        "Email Capture Transaction"    
    FROM {{ ref('cust_transaction__report')}}
    
{% endset %}


{{ 
    audit_helper.compare_queries(
        a_query=old_cust_tran,
        b_query=new_cust_tran,
        primary_key = [ "Location Key", "Date Key"],
        summarize = true
        
    )
    
}}

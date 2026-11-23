SELECT 
    sap_number AS "SAP #",
    sap_number_6_digit_key AS "SAP # 6-Digit Key", 
	associate_name AS "Associate Name",   
	home_store AS "Home Store",   
    home_store AS "Home Store Location Key",
	job_title AS "Job Title",    
	email_address AS "Email Address",   
	job_title_sort AS "Job Title Sort",  
    CASE 
        WHEN sap_number = '00000000' THEN NULL
        ELSE 1 
    END AS row_num,
    CASE 
        WHEN withdrawn_associates_flag THEN 'Withdrawn Associates Only'
        ELSE 'Exclude Withdrawn Associates'
    END AS "Withdrawn Associates Flag",   
	time_type AS "Time Type"   
FROM {{ ref('store_associates') }}
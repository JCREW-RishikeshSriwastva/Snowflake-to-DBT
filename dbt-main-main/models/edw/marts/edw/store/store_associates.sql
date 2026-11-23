SELECT 
    sap_number,
    sap_number_6_digit_key, 
	associate_name,   
	home_store,   
	job_title,    
	email_address,   
	job_title_sort,   
    withdrawn_associates_flag,   
	time_type    
FROM {{ ref('int_store_dedupe_associates') }}
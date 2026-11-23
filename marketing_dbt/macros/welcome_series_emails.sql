{#-
    SFMC welcome-series email names used to flag bot loyalty enrollments (bounced welcome emails).
    Copied from the customer / transaction procedures; duplicate FA entries removed (result unchanged).
-#}
{% macro welcome_series_emails(brand) -%}
    {%- set emails = {
        'JC': [
            'JC_Welcome_Series_day_2_non purchasers', 'JC_Welcome_Series_day_2_purchasers',
            'JC_Welcome_Series_day_25_non_clickers', 'JC_Welcome_Series_Day3_M', 'JC_Welcome_Series_Day3_W',
            'Welcome_JC_W1_Call_Center', 'Welcome_JC_W1_Footer', 'Welcome_JC_W1_JCR_Popup', 'Welcome_JC_W1_Store',
            'FY25_Footer_JC_Welcome_Series_T3', 'FY25_JCP_Welcome_Series_T2_15Off_NonPurchaser',
            'FY25_Footer_JC_Welcome_Series_T4_TopRated', 'FY25_JCP_Welcome_Series_T3_Purchaser',
            'FY25_JCP_Welcome_Series_T3_15Off_NonPurchaser', 'FY25_JCP_Welcome_Series_T4_15Off_TopRated_NonPurchaser',
            'FY25_Store_JCP_Welcome_Series_T1', 'FY25_Footer_JC_Welcome_Series_T1', 'FY25_Footer_JC_Welcome_Series_T2',
            'FY25_JCP_Welcome_Series_T1_15Off', 'FY25_Store_JCP_Welcome_Series_T3',
            'FY25_Store_JCP_Welcome_Series_T4_TopRated', 'FY25_JCP_Welcome_Series_T2_Purchaser'
        ],
        'FA': [
            '20230821_FA_Welcome_Collegiate', 'FA_Welcome_BC_Lightbox_B_Touch1', 'FA_Welcome_BC_Lightbox_Touch1',
            'FA_Welcome_BC_Lightbox_Touch2', 'FA_Welcome_BC_Lightbox_Touch3', 'FA_Welcome_BC_Lightbox_Touch4',
            'FA_Welcome_Loyalty_Touch1_Lot5', 'FA_Welcome_Online_Footer_Touch1', 'FA_Welcome_Online_Footer_Touch2',
            'FA_Welcome_Online_Footer_Touch3', 'FA_Welcome_Online_Footer_Touch4', 'FA_Welcome_Store_Touch1 - Lot 9',
            'FA_Welcome_Store_Touch1 - Lot 9_202402', 'FA_Welcome_Store_Touch2_Lot8', 'FA_Welcome_Store_Touch2_Lot8_202402',
            'FA_Welcome_Store_Touch3 Lot 10', 'FA_Welcome_Store_Touch3_Lot_10_202402', 'FA_Welcome_Store_Touch3_Lot9',
            'FA_Welcome_Store_Touch4_202402'
        ],
        'MW': [
            'Welcome_1_MW_2025_T1', 'MW_Welcome_Dynamic_T2', 'MW_Welcome_Dynamic_T3', 'MW_Welcome_Dynamic_T4_NonPurc',
            '2024_MW_Welcome_T1_CallCenter', '2024_MW_Welcome_T1_Footer', '2024_MW_Welcome_T1_InsiderWeb',
            '2024_MW_Welcome_T1_Resale', '2024_MW_Welcome_T1_StorePOS', '2024_MW_Welcome_T1_Sweeps',
            '2024_MW_Welcome_T2', '2024_MW_Welcome_T3', '2024_MW_Welcome_T4', 'LoyaltyWelcome_SignedUpCallCe',
            'LoyaltyWelcome_SignedUpInStor', 'LoyaltyWelcome_SignedUpOnline'
        ]
    } -%}
    ({%- for e in emails[brand] %}'{{ e | replace("'", "''") }}'{% if not loop.last %}, {% endif %}{% endfor -%})
{%- endmacro %}

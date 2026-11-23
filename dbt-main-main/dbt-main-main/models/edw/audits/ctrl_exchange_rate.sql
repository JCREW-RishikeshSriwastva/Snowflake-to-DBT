/*
    Notes:
    To get the detailed rows that are not aligned, take the snowflake query generated from this model
            and replace: select * from final
                with: select * from all_records where in_a = false or in_b = false order by 1

*/

{% set old_exchange_rate %}

SELECT 
 exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        -- max (EXCHANGE_RATE) as EXCHANGE_RATE      # We have new calculation logic for missing data, so skip this 
FROM {{ ref('stg_edw__t_exchange_rate') }}
WHERE exchange_rate_date>='2015-01-01'
  AND exchange_rate_type = 'M'
  AND target_currency = 'USD'
  AND source_currency IN ('CAD', 'EUR', 'GBP', 'HKD')
GROUP BY all


{% endset %}

{% set new_exchange_rate %}
    SELECT       
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        -- max (EXCHANGE_RATE) as EXCHANGE_RATE      # We have new calculation logic for missing data, so skip this 
    FROM {{ ref('fact_exchange_rate') }}
    WHERE exchange_rate_date>='2015-01-01'
      AND exchange_rate_type = 'M'
      AND target_currency = 'USD'
      AND source_currency IN ('CAD', 'EUR', 'GBP', 'HKD')
      -- Gap-filled dates are intentional additions vs legacy; exclude from parity.
      AND source_system <> 'dbt_model_exchange_rate'
   GROUP BY all
{% endset %}


{{ 
    audit_helper.compare_queries(
        a_query=old_exchange_rate,
        b_query=new_exchange_rate,
        primary_key = ['EXCHANGE_RATE_TYPE', 'EXCHANGE_RATE_DATE', 'SOURCE_CURRENCY', 'TARGET_CURRENCY'],
        summarize = true        
    )
}}

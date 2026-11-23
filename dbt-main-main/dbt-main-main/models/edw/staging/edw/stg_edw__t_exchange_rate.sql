/*
The objective of the T_ Stagging DBT models is to load historical data one time and append it to the final DBT marts.
It won't be reused in any other Models.

Once the new DBT marts are signed off by the PBI team and the models have been running successfully for an agreed validation period, the T_ tables will be dropped. Going forward, all historical data and new incremental data will reside only in the DBT marts.

As part of this effort, all references to T_EXCHANGE_RATE will be fully cleaned up across the DBT models.

To support this approach, I propose bringing minimally required, pre-aggregated data from the T_ tables at a grain agreed upon by the PBI team and other downstream users. This will eliminate unnecessary calculations within DBT models and significantly reduce model complexity.

By pre-calculating data based on actual PBI and consumer usage patterns, we:

Reduce the overall row count pulled from the source

Simplify DBT transformations

Improve performance and development speed

Enable cleaner validation and faster sign-off through control reports

If needed, we can discuss the historical data loading strategy in more detail.
*/

WITH

source AS (

    SELECT * FROM {{ source('edw', 't_exchange_rate') }}

),

grouped AS (
    SELECT
        'M' AS exchange_rate_type,
        src_currency AS source_currency,
        target_currency,
        TO_DATE(calday, 'YYYYMMDD') AS exchange_rate_date,
        MAX(zex_rate) AS exchange_rate
    FROM source
    GROUP BY ALL

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['exchange_rate_type','exchange_rate_date', 'source_currency', 'target_currency']) }} AS pk,
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate
       --, CURRENT_TIMESTAMP AS last_synced_at,
       -- false AS is_deleted
    FROM grouped

)

SELECT * FROM renamed

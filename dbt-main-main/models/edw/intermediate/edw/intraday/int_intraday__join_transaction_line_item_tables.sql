WITH sale_line_item AS (
    SELECT
        line_item_id,
        transaction_id,
        organization_id,
        return_flag,
        sale_line_item_type_code,
        sale_type_code,
        item_id,
        original_store_number,
        last_synced_at,
        CASE
            WHEN return_flag = False THEN quantity
            ELSE quantity * (-1)
        END AS adjusted_quantity,
        CASE
            WHEN item_id IN ('609', '606', '608') THEN FLOOR(gross_amount)
            WHEN item_id = '1504' THEN extended_amount
            ELSE net_amount
        END AS adjusted_amount,
        CASE
            WHEN (
                return_flag = True
                OR sale_line_item_type_code = 'ORDER'
            ) THEN 'R'
            ELSE 'P'
        END AS r_p_flag
    FROM {{ ref("stg_posp__trl_sale_lineitm") }}
    {{ limit_posp_staging('Business_Date') }}
),

item AS (
    SELECT
        item_id,
        organization_id,
        merchandise_level_3
    FROM {{ ref("stg_posp__itm_item") }}
),

timezones AS (
    SELECT
        store_number,
        snowflake_timezone
    FROM {{ ref("store") }}
),

trans AS (
    SELECT
        transaction_id,
        transaction_sequence,
        workstation_id,
        trans.store_number,
        CAST(trans.store_number as varchar) as store_number_string,
        timezones.snowflake_timezone,
        calendar_day,
        {{ convert_from_ntz_by_timezone(timestamp_col='end_datetime') }} AS end_datetime_est,
        TO_DATE(end_datetime_est) AS calendar_day_est,
        sale_hour,
        TO_CHAR(end_datetime_est, 'HH24') AS sale_hour_est,
        business_date,
        end_datetime,
        transaction_status_code,
        transaction_type_code
    FROM {{ ref("stg_posp__trn_trans") }} trans
    LEFT JOIN timezones 
        ON (timezones.store_number = store_number_string)
    {{ limit_posp_staging('Business_Date') }}
),

rtrans_line_item AS (
    SELECT
        line_item_id,
        void_flag
    FROM {{ ref("stg_posp__trl_rtrans_lineitm") }}
    {{ limit_posp_staging('Business_Date') }}
),

trl_rtrans AS (
    SELECT
        transaction_id,
        party_id,
        organization_id
    FROM {{ ref("stg_posp__trl_rtrans") }}
    {{ limit_posp_staging('Business_Date') }}
),

void_transaction AS (
    SELECT
        voided_transaction_id,
        voided_transaction_sequence
    FROM {{ ref("stg_posp__trn_post_void_trans") }}
    {{ limit_posp_staging('voided_business_date') }}
),

cost AS (
    SELECT
        item_id,
        store_number,
        unit_cost
    FROM {{ ref("int_intraday__get_most_recent_item_cost") }}
)

SELECT
    sale_line_item.return_flag,
    sale_line_item.original_store_number,
    sale_line_item.r_p_flag,
    item.merchandise_level_3,
    trans.transaction_sequence,
    trans.workstation_id,
    sale_line_item.adjusted_quantity,
    trans.store_number,
    trans.calendar_day,
    trans.calendar_day_est,
    trans.sale_hour,
    trans.sale_hour_est,
    trans.end_datetime,
    trans.snowflake_timezone,
    trans.transaction_status_code,
    trans.transaction_type_code,
    rtrans_line_item.void_flag,
    sale_line_item.sale_line_item_type_code,
    sale_line_item.item_id,
    CASE
        WHEN return_flag = True THEN COALESCE(cost.unit_cost, 0) * -1
        ELSE COALESCE(cost.unit_cost, 0)
    END AS retail_cost,
    sale_line_item.adjusted_amount,
    sale_line_item.sale_type_code,
    sale_line_item.last_synced_at,
    void_transaction.voided_transaction_sequence
FROM sale_line_item
INNER JOIN trans
    ON (sale_line_item.transaction_id = trans.transaction_id)
INNER JOIN rtrans_line_item
    ON (sale_line_item.line_item_id = rtrans_line_item.line_item_id)
INNER JOIN trl_rtrans
    ON (sale_line_item.transaction_id = trl_rtrans.transaction_id)
LEFT JOIN item
    ON (sale_line_item.item_id = item.item_id)
        AND sale_line_item.organization_id = item.organization_id
LEFT JOIN cost
    ON sale_line_item.item_id = cost.item_id
        AND CAST(IFF(sale_line_item.original_store_number = 0, trans.store_number, sale_line_item.original_store_number) as varchar) = cost.store_number
LEFT JOIN void_transaction
    ON (trans.transaction_id = void_transaction.voided_transaction_id)


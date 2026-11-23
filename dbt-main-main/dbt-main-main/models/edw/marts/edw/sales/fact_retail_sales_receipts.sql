{{
    config(
        materialized='incremental',
        unique_key=['store_number', 'posting_date', 'material_id', 'receipt_number',
                    'pos_register_number', 'condition_type', 'condition_sequence_number',
                    'transaction_type_code'],
        incremental_strategy='merge',
        on_schema_change='sync_all_columns'
    )
}}

{#
    fact_retail_sales_receipts — POS Retail Sales Receipts Fact Table.

    Replaces EDW.ANALYTICS.T_SALES_PAYMENT (previously loaded from SAP BW InfoCube Z_C07_15).

    Star schema design:
      - Surrogate key references: product_key (dim_product), location_key (store), date_key (dim_retail_calendar)
      - Degenerate dimensions: receipt_number, pos_register_number, cashier, etc.
      - Measures: stored in document currency. USD conversion owned by BI semantic layer.

    Grain: store_number + posting_date + material_id + receipt_number + pos_register_number
           + condition_type + condition_sequence_number + transaction_type_code

    POS/Retail channels: F4 (Factory), R3 (Retail), R6 (Outlet)
#}

WITH payment AS (

    SELECT * FROM {{ ref('int_sales__calculate_retail_receipts') }}
    {% if is_incremental() %}
    WHERE last_synced_at > (SELECT MAX(updated_at) FROM {{ this }})
    {% endif %}

),

-- Surrogate key lookups for star schema
dim_product AS (

    SELECT
        product_key,
        material_id
    FROM {{ ref('dim_product') }}

),

dim_store AS (

    SELECT
        location_key,
        store_number
    FROM {{ ref('store') }}

)

SELECT
    -- Primary key
    {{ dbt_utils.generate_surrogate_key(['p.store_number', 'p.posting_date', 'p.material_id',
        'p.receipt_number', 'p.pos_register_number', 'p.condition_type',
        'p.condition_sequence_number', 'p.transaction_type_code']) }} AS pk,

    -- Surrogate keys (star schema foreign keys)
    dp.product_key,
    ds.location_key,
    -- calendar dimensiondate_key is always identical in value to p.posting_date. Deriving it inline
    -- avoids a no-op join back through the dimension just to fetch a value we already have.
    p.posting_date AS date_key,

    -- Natural keys / Grain
    p.store_number,
    p.posting_date,
    p.material_id,
    p.receipt_number,
    p.pos_register_number,
    p.condition_type,
    p.condition_sequence_number,
    p.transaction_type_code,

    -- Time
    p.transaction_time,
    p.sale_hour,

    -- Degenerate dimensions (not available via dim FK joins)
    p.cashier_number,
    p.sales_associate_number,
    p.payment_method_code,
    p.card_type,
    p.card_number_masked,
    p.is_client_transaction,
    p.is_appointment_transaction,
    p.is_event_transaction,
    p.markdown_status,
    p.bonus_buy_coupon_number,
    p.sales_uom,
    p.document_currency,
    p.promotion,

    -- Measures (in document currency)
    p.net_sales_excluding_tax,
    p.net_sales_including_tax,
    p.sales_cost,
    p.tender,
    p.commission,
    p.price_reduction,
    p.price_difference,

    -- Quantities (currency-independent)
    p.sales_base_quantity,
    p.sales_quantity,
    p.condition_count,
    p.receipt_item_count,
    p.transaction_count,

    -- Metadata
    CURRENT_TIMESTAMP() AS updated_at

FROM payment AS p

LEFT JOIN dim_product AS dp
    ON p.material_id = dp.material_id

LEFT JOIN dim_store AS ds
    ON p.store_number = ds.store_number

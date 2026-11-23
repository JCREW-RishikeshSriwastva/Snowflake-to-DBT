{% test purchase_has_transaction_id(model, column_name) %}
    SELECT *
    FROM {{ model }}
    WHERE is_purchase
        AND {{ column_name }} IS NULL
{% endtest %}
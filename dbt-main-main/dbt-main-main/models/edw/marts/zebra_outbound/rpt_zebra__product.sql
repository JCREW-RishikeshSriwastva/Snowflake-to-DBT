{{ config(materialized='view') }}

select
    {{ dbt_utils.star(from=ref('int_zebra_outbound__join_product_attributes')) }}
from {{ ref('int_zebra_outbound__join_product_attributes') }}

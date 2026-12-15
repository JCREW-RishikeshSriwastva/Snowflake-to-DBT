{{ config(materialized='ephemeral') }}

-- Customer status type junk dimension with numeric sort codes (replaces USP_POPULATE_TRANSACTION_STATUS_TYPE_ALL_ADHOC ->
-- RPT."Transaction - Status Type All"). Same hash as dim_transaction_status_type, but the four status columns are
-- 1 = New, 2 = Continuing, 3 = Reactivated. MW uses C_STATUSTYPE*, J.Crew/Factory also reads C_STATUSTYPE* (not the
-- brand-level columns), exactly as the procedure does.
-- Grain: one row per hashkey_statustypeall.
{% set status_columns = ['c_statustype', 'c_statustypefm', 'c_statustypefq', 'c_statustypefy'] %}

with statuses as (

    {%- for b in ['mw', 'jc'] %}
    select distinct {% for c in status_columns %}t.{{ c }}{% if not loop.last %}, {% endif %}{% endfor %}
    from {{ ref('stg_cdp_' ~ b ~ '__transactionsummary') }} as t
    where year(t.transactiondate) >= {{ var('junk_dimension_start_fiscal_year') }}
    {% if not loop.last %}union{% endif %}
    {%- endfor %}

)

select distinct
    {%- for c in status_columns %}
    case {{ c }} when 'New' then 1 when 'Continuing' then 2 when 'Reactivated' then 3 end as {{ ['status_type', 'status_type_fiscal_month', 'status_type_fiscal_quarter', 'status_type_fiscal_year'][loop.index0] }},
    {%- endfor %}
    {{ legacy_hash_key(status_columns) }} as hashkey_statustypeall
from statuses

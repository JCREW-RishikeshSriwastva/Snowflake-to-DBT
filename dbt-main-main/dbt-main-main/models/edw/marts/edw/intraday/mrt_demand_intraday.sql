

with headers as (

    select * from {{ ref('stg_mao__ord_order') }}

    where _fivetran_deleted = false
    
    -- for current date only
    and order_date = {{ get_today_est() }}
    

),

lines as (

    select * from {{ ref('stg_mao__ord_order_line') }}

    where _fivetran_deleted = false

),


items as (

    select * from  {{ ref('stg_mao__itm_item') }}

    where _fivetran_deleted = false

),




join_header_line_item as (
  
    select 

        {{ get_demand_columns() }}

    
from headers

-- inner join, which will remove any header or line orphans
inner join lines
on headers.order_pk = lines.order_pk

left outer join items
on lines.item_id = items.item_id


where demand_direct_filter = 'Y'

),

sap_costs_prep as (

    select
        plant,
        material_id,
        unit_cost,
        row_number() over (partition by material_id,plant order by last_synced_at desc) as cost_row_number
    
    from {{ ref('stg_sap__mbew') }} 
  
    where is_deleted = ''
    and (plant,material_id) in (select distinct fulfilling_plant,item_id from join_header_line_item)
  
),


sap_costs as (

  select *
  from sap_costs_prep
  where cost_row_number = 1

),


demand_order_lines as (

    select 
        order_date,
        order_hour,
        order_id,
        order_pk,
        order_line_pk,
        distribution_channel_id,
        selling_plant,
        fulfilling_plant,
        item_id,
  
        demand_qty,
        demand_amount,
        case when is_cancelled_return_line = 1 then 0 else coalesce(sap_costs.unit_cost, 0) * demand_qty end as demand_cost,

        last_synced_at

    from join_header_line_item
    
    left outer join sap_costs
    on join_header_line_item.fulfilling_plant = sap_costs.plant
    and join_header_line_item.item_id = sap_costs.material_id

    --group by all

),


final as (

    select 
        order_date,
        order_hour,
        distribution_channel_id,

        count(distinct order_id) as num_orders,
        sum(demand_qty) as demand_qty,
        sum(demand_amount) as demand_amount,
        sum(demand_cost) as demand_cost,

        max(last_synced_at) as last_synced_at,
        current_timestamp as updated_at

    from demand_order_lines

    group by all

)

select * from final

{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='transaction_date',
        on_schema_change='sync_all_columns'
    )
}}

with affected_dates as (

    -- on incremental: find all calendar_day values that had any row updated in the last 7 days,
    -- then re-read ALL source rows for those dates so aggregates are never partial sums.
    -- on full refresh: no filter, all dates flow through.
    select distinct calendar_day
    from {{ ref('stg_edw__t_sales') }}
    {% if is_incremental() %}
    where updated_at >= dateadd(
            day, -7,
            convert_timezone('America/New_York', current_timestamp())::date
          )
    {% endif %}

),

filtered_sales as (

    select
        calendar_day,
        distribution_channel,
        store_number,
        material_id,
        is_enterprise,
        fulfillment_location,
        markdown_status,
        sales_at_retail_value,
        sales_quantity_in_sales_unit,
        sales_in_cost_value,
        sold_at_price,
        is_return,
        updated_at
    from {{ ref('stg_edw__t_sales') }}
    where sales_quantity_in_sales_unit  <> 0
      and sold_at_price                 <> 0
      and calendar_day in (select calendar_day from affected_dates)

),

enriched as (

    select
        s.calendar_day,
        s.distribution_channel,
        {{ get_brand(get_distribution_channel_brand('s.distribution_channel')) }}   as brand,
        {{ get_sales_channel('s.distribution_channel') }}                           as channel,
        s.store_number,
        s.is_enterprise,
        s.fulfillment_location,
        s.markdown_status,
        case when s.markdown_status = 'M' then 'Markdown' else 'Regular' end        as markdown_reg_sales,
        p.cm_cdt1                                                                   as base_style_id,
        p.generic_id,
        p.color_code,
        s.sales_at_retail_value,
        s.sales_quantity_in_sales_unit,
        s.sales_in_cost_value,
        div0null(s.sold_at_price, s.sales_quantity_in_sales_unit) as unit_sold_price,
        case when s.is_return then 0 else s.sales_quantity_in_sales_unit end         as ship_sales_units,
        case when s.is_return then 0 else s.sales_at_retail_value end                as ship_sales_amount,
        case when s.is_return then s.sales_quantity_in_sales_unit else 0 end         as return_units,
        case when s.is_return then s.sales_at_retail_value else 0 end                as return_amount,
        s.updated_at
    from filtered_sales s
    -- inner join is intentional: base_style_id, generic_id and color_code are grain columns
    -- and cannot be null. rows with no product match would produce unusable null-keyed groups.
    inner join {{ ref('stg_edw__t_product') }} p
        on ltrim(s.material_id, '0') = ltrim(p.material_id, '0')

),

aggregated as (

    select
        calendar_day                                                                as transaction_date,
        brand,
        distribution_channel,
        channel,
        store_number,
        is_enterprise                                                               as is_enterprise_selling,
        fulfillment_location,
        markdown_status,
        markdown_reg_sales,
        base_style_id,
        generic_id,
        color_code,
        sum(sales_at_retail_value)                                                  as net_sales_amount,
        sum(sales_quantity_in_sales_unit)                                           as net_sales_units,
        sum(sales_in_cost_value)                                                    as net_sales_cost,
        sum(ship_sales_units)                                                       as ship_sales_units,
        sum(ship_sales_amount)                                                      as ship_sales_amount,
        sum(return_units)                                                           as return_units,
        sum(return_amount)                                                          as return_amount,
        max(unit_sold_price)                                                        as current_price,
        max(updated_at)                                                             as max_source_updated_at,
        convert_timezone('America/New_York', current_timestamp())                   as updated_at
    from enriched
    group by
        calendar_day,
        distribution_channel,
        brand,
        channel,
        store_number,
        is_enterprise,
        fulfillment_location,
        markdown_status,
        markdown_reg_sales,
        base_style_id,
        generic_id,
        color_code

)

select
    transaction_date,
    brand,
    distribution_channel,
    channel,
    store_number,
    is_enterprise_selling,
    fulfillment_location,
    markdown_status,
    markdown_reg_sales,
    base_style_id,
    generic_id,
    color_code,
    ship_sales_units,
    ship_sales_amount,
    return_units,
    return_amount,
    net_sales_units,
    net_sales_amount,
    net_sales_cost,
    round(
        div0null(
            sum(net_sales_cost) over (partition by base_style_id, color_code, channel),
            sum(net_sales_units) over (partition by base_style_id, color_code, channel)
        ), 2
    ) as net_auc,
    current_price,
    max_source_updated_at,
    updated_at
from aggregated
where ship_sales_amount >=0 and ship_sales_units>=0
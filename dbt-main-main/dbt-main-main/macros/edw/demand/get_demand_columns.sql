{% macro get_demand_columns() %}

         -- this is the common list of demand columns for mulitple demand models
        -- this is be revisited as needed

        -- get data directly from the stages
        
        -- order header data

        headers.order_pk,
        headers.order_id,

        headers.order_date,
        headers.order_hour,
        headers.order_time,

        headers.brand_id,
        headers.brand,
        headers.org_id,
        headers.is_archived_org_id,
        headers.distribution_channel_id,
        headers.selling_location_id,
        headers.is_confirmed,
        headers.is_on_hold,
        headers.is_dropship,
        headers.order_type_id,
        headers.order_type_group,
        headers.order_sub_type,
        headers.min_fulfillment_status_id as order_min_fulfillment_status_id,
        headers.max_fulfillment_status_id as order_max_fulfillment_status_id,
        headers.min_return_status_id,
        headers.max_return_status_id,
        headers.payment_status_id,
        headers.payment_status,
        headers.employee_number,
        headers.special_handling,
        headers.return_line_count,
        headers.is_archive_in_progress,

        headers.created_at as order_created_at,
        headers.updated_at as order_updated_at,

        headers._fivetran_synced as order_fivetran_synced,
        headers._fivetran_deleted as order_fivetran_deleted,
  

        -- order line data

        lines.order_line_pk,
        lines.order_line_id,
        lines.item_id,
        lines.item_barcode,
        lines.item_description,  -- for testing for now
        
        lines.physical_origin_id,
        lines.line_selling_location_id,
        lines.pickup_store,
        lines.line_is_cancelled,
        lines.line_is_on_hold,
        lines.is_cancelled_return_line,
        lines.return_type,
        lines.is_even_exchange,
        lines.quantity,
        lines.line_subtotal_net_discounts,
        lines.original_unit_price,
        lines.unit_price,
        lines.line_fulfill_status_group,
        lines.line_fulfill_status,
        lines.line_return_status,
        lines.line_min_fulfillment_status_id,
        lines.line_max_fulfillment_status_id,
        -- lines.demand_holding_status,
        lines.is_gift_card,
        lines.ext_egcemail,
        lines.is_gift_card_with_email,
        lines.allocated_to_future_supply,
        lines.is_current_backorder,
        lines.delivery_method_id,
        lines.ent_selling_flag,
        lines.order_line_sub_total,
        lines.total_discount_on_item,
        lines.cancelled_order_line_sub_total,
        lines.cancelled_total_discounts,
        lines.parent_order_id,
        lines.parent_order_line_id,
        lines.parent_order_line_created_at,

        lines.created_at as order_line_created_at,
        lines.updated_at as order_line_updated_at,

        lines._fivetran_synced as order_line_fivetran_synced,
        lines._fivetran_deleted as order_line_fivetran_deleted,
        

        -- item data

        items.item_cost,
        items.style,
        items.upc_code,

        -- assuming non merch item if not item master is found (handles old orders with blank item/item barcodes)
        case when items.is_non_merch is null 
             then true
             else items.is_non_merch
        end as is_non_merch_item,

        


        -- add more transformed columns

        case when distribution_channel_id in ('I0','M1') then 'LBDI'
            when distribution_channel_id in ('I4','M4') then 'LBDF'
            when distribution_channel_id in ('I6','M6') then 'LBDM'
            else line_selling_location_id
        end as selling_plant,
        
        --  determine the fulfilling plant
        case when physical_origin_id != 'LDC' then ltrim(physical_origin_id,'0')
             when distribution_channel_id in ('I0','M1') then 'LBDI'
             when distribution_channel_id in ('I4','M4') then 'LBDF'
             when distribution_channel_id in ('I6','M6') then 'LBDM'
             else ltrim(physical_origin_id,'0')
        end as fulfilling_plant,


        -- get the max fivetran sync for freshness test

        case when order_line_fivetran_synced > order_fivetran_synced 
             then order_line_fivetran_synced
             else order_fivetran_synced
        end as last_synced_at,


        -- get the max updated_at for incrementals

        case when order_line_updated_at > order_updated_at
             then order_line_updated_at
             else order_updated_at
        end as last_updated_at,


        -- A. demand qty/dlr/cost and markdown status

        -- quantity
        
        case
            when lines.is_cancelled_return_line = 1 then 0                                                      -- why this?
            when lines.line_is_cancelled = 1                                                                         -- why this?
                 then case when lines.return_type in ('Refund','Uneven Exchange','Even Exchange') then -1 else 1 end                                                               
            when lines.return_type in ('Refund','Uneven Exchange','Even Exchange') then lines.quantity * -1     -- flip the sign for the returns/returns of exchange 
            else lines.quantity
        end as demand_qty,
        

        -- demand amount (extended the final price by qty)
        -- we add the subtotals (order and cancel subtotals mutually exclusive) * appropriate qty
        -- why do we multiple a cancel always by 1 and not the quantity?
       
        case
            when lines.is_cancelled_return_line = 1 then 0
            else lines.line_subtotal_net_discounts * case when lines.line_is_cancelled = 1 then 1 else lines.quantity end
        end as demand_amount,
        
        
        -- demand cost
        -- extending by the demand qty (which is signed)
        -- what happens when the item cost is updated in MAO, wont that impact old orders in this view?
        -- for intraday its fine as its today only, but for order level marts...
        -- deferring until the mart, so we can get the sap cost

        --case
        --    when is_cancelled_return_line = 1 then 0
        --    else coalesce(items.item_cost, 0) * demand_qty
        --end as demand_cost,
        
        
        -- markdown status
        -- check the if there are discounts and the cents of the price
        -- 'F' = Full Price, 'M' = markdown, 'P' = promo
        -- we need to revisit this for the promo code check (may need to move this out to mrt_demand)
        
        case
            when lines.original_unit_price = lines.line_subtotal_net_discounts then 'F'
            when mod(lines.line_subtotal_net_discounts,1) in (0.99, 0.50, 0.97) then 'M'
            else 'P'
        end as markdown_status,



        -- B. convert order line to legacy status codes

        -- legacy line status code

        case
            -- gift cards
            when lines.line_min_fulfillment_status_id in ( '1000','1000.500')
                 and lines.is_gift_card_with_email = 1
            then 'EGC'
            when 
                lines.line_min_fulfillment_status_id in ( '1000','1000.500')
                and is_gift_card_with_email = 1
                and lines.line_is_on_hold = 1
            then 'EGH'
            when lines.line_min_fulfillment_status_id = '7000'
                 and is_gift_card_with_email = 1
            then 'EGV'

            -- pre-released
            when is_current_backorder = 1                                                                      -- change made
            then 'K1'
            when lines.line_min_fulfillment_status_id IN ('1000', '1000.500','1500','2000')                      -- change made
            then 'S'
            when lines.line_min_fulfillment_status_id IN ('3000', '3500')                                        -- change made
            then 'O'

            -- released
            when lines.line_min_fulfillment_status_id IN ('3600', '3700')
                 and lines.DELIVERY_METHOD_ID in ('ShipToStore', 'PickUpAtStore')
            then 'V'
            when lines.line_min_fulfillment_status_id IN ('3600', '3700')
            then 'O'

            -- fulfilled
            when lines.line_min_fulfillment_status_id IN ('7000','7500','7000.100')
            then 'V'

            -- orginal order line returned
            when lines.line_min_fulfillment_status_id in ('8500', '8000')
            then 'R'

            -- return orders  (store returns and dc returns)
            when lines.line_min_fulfillment_status_id = '18000' 
                 and headers.order_type_id in ('Store Return', 'Completed Store Return')
            then 'RZ'
            when lines.line_min_fulfillment_status_id = '18000'
            then 'S'
            
            -- return orders pending
            when lines.line_min_fulfillment_status_id IN ('11000')
            then 'RM'
            when lines.line_min_fulfillment_status_id IN ('13000', '15000')
            then 'S'

            -- cancels
            when lines.line_min_fulfillment_status_id IN ('9000', '19000')
            then 'X'
            
            -- more needed?
            --when lines.line_min_fulfillment_status_id = '7000' then ('H1') 
            
            -- scenario not currently accounted for
            else 'TBD'
        
        end as legacy_order_line_status_cd,


        -- legacy line status desc
        
        case legacy_order_line_status_cd
            when 'BX' then 'Backorder in Risk of Cancel'
            when 'CNR' then 'Cancel Request'
            when 'EGC' then 'Electronic Gift Card'
            when 'EGH' then 'Electronic Gift Card - Hold'
            when 'EGV' then 'Electronic Gift Card - Shipped'
            when 'G' then 'General Error'
            when 'H1' then 'Hold'
            when 'K1' then 'Backorder'
            when 'O' then 'Open'
            when 'R' then 'Return'
            when 'RM' then 'Pre-Return Refund'
            when 'RZ' then 'Return to Store'
            when 'S' then 'New Order/Return'            --changed it from just 'Return'
            when 'V' then 'Shipped'
            when 'X' then 'Cancelled'
            else legacy_order_line_status_cd || ' status'
        end as legacy_order_line_status,



        -- legacy header status code

        case
            -- payment fraud
            --when headers_HOLD.HOLD_TYPE = 'PaymentFraud' then 'F'

            -- hold return
            when headers.min_return_status_id = '11000'
                 and headers.is_on_hold = '1' 
            then 'I'

            -- ship complete
            when headers.min_fulfillment_status_id like '7%'
                 and headers.payment_status_id = '1000.000' 
            then 'V'
            
            -- order complete (order fullfilled or return order returned)
            when headers.min_fulfillment_status_id like '7%'   
                or headers.min_return_status_id = '18000'
            then 'C'

            -- entire cancelled order (is the 1500 part right?)
            when headers.min_fulfillment_status_id = '9000'
                 or headers.min_return_status_id = '19000'
                 or (headers.min_fulfillment_status_id = '1500'                  -- is this when they autocancel a 1500 if no inventory is found?
                     and headers.max_fulfillment_status_id = '1500')
            then 'X'
            
            -- newly submitted order or return order
            when headers.max_fulfillment_status_id in ('1000','1000.500','2000.500')
                 or headers.max_fulfillment_status_id between '2000' and '6900'
                 or headers.max_return_status_id IN ('11000', '13000', '15000', '18000', '19000')
            then 'S'
            
            -- order partial complete (as order complete already passed, then just looking for something fulfilled or canceled)
            when headers.max_fulfillment_status_id between '7000' and '9000'
            then 'T'
            
            -- released (is this right?, does it conflict with 'S' above for the 3000's)
            when headers.min_fulfillment_status_id = '3000'
                 or headers.min_return_status_id IN ('15000') 
            then 'U'
            
            -- scenario not accounted for
            else 'TBD'

        end as legacy_order_header_status_cd,


        -- legacy header status desc
       
       case legacy_order_header_status_cd
            when 'C' then 'Order is COMPLETE'
            when 'F' then 'Fraud Review Order'
            when 'I' then 'Hold Return'
            when 'N' then 'Blue Martini Order Never Submitted'
            when 'P' then 'Shell Order'
            when 'S' then 'New Order'
            when 'T' then 'Order Partially Complete'
            when 'U' then 'Order is Released'
            when 'V' then 'Ship Complete'
            when 'W' then 'Order Ready for Release'
            when 'X' then 'Entire Order is Cancelled'
            else legacy_order_header_status_cd || ' status'
        end as legacy_order_header_status,



        -- C. order type 

        -- added logic to put refund giftcards into same order_type as the rest of the lines
        
        case
            when order_type_id = 'Stock Reduction Order' then 'SRO'                     -- do we really want this? we will need an SRO_RET then
            when return_type = 'Refund' then 'RET'
            when return_type in ('Even Exchange', 'Uneven Exchange') then 'EXC'         -- this is the return side of an exchange
            when is_even_exchange = 1 then 'EXC'                                        -- this is the order side of an exchange
            when payment_status like '%Refund%' then                                    -- this handled refund gift cards 
                 case when order_type_group = 'Return' then 'RET' 
                      else case when lines.is_gift_card = 1 and return_line_count > 0 
                                then 'EXC' 
                                else 'ORD' 
                           end         
                 end                                                                    
            else 'ORD'
        end as order_type,


        -- D. Filter Flags

        -- Demand Flag  (need to confirm logic) 

        -- do we whitelist order type ids or blacklist them?
        -- do we need to look at all the order_type_ids to ensure covered
        -- are there any other fields we need to consider
        -- what about Nordstrom non drop ships
        -- should this flag match the demand_direct_filter

        CASE
            when headers.is_confirmed = 0 then 'N'                                       -- unconfirmed orders not considered demand yet
            when is_non_merch_item = 1 then 'N'                                          -- added field in the order line stage
            when headers.order_type_group = 'Order' then 'Y'                             -- added field in the order header stage
            when headers.order_type_id = 'NORDSTROM' and headers.is_dropship then 'N'                             -- nordstrom dropships
            when headers.order_type_id = 'CallCenter Order' and headers.min_return_status_id is null then 'Y'     -- call center orders (not returns)
            else 'N'                                                                                              -- returns
        end as demand_flag,



        -- Demand Orders

        CASE when headers.order_type_group = 'Order'
              and order_type = 'ORD'                            -- should exchanges get in here at all, especially if net dollar is not 0
              and headers.is_confirmed = 1
              and is_non_merch_item = 0
             then 'Y'
             else 'N'
        END as demand_direct_filter,


        -- Cancelled Orders

        CASE when headers.order_type_group = 'Order'
              and order_type in ('ORD','EXC') 
              and headers.is_confirmed = 1
              and is_non_merch_item = 0
              and line_fulfill_status = 'Cancelled'
             then 'Y'
             else 'N'
        END as cancel_filter,


        -- Back Orders

        CASE when headers.order_type_group = 'Order'
              and order_type in ('ORD','EXC') 
              and headers.is_confirmed = 1
              and is_non_merch_item = 0
              and is_current_backorder = 1
             then 'Y'
             else 'N'
        END as backorder_filter,


        -- return Orders (what about cancelled returns?)

        CASE when headers.order_type_group = 'Return'
              and order_type = 'RET'                            
              and headers.is_confirmed = 1
              and is_non_merch_item = 0
             then 'Y'
             else 'N'
        END as return_filter

{% endmacro %}
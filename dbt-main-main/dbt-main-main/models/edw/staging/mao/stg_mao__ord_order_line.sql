
with

source as (

     SELECT * FROM {{ source('src_default_order__mao', 'ord_order_line') }}

),

renamed as (

    SELECT 

        -- -- taking just the columns we need so far.  Will revisit as needed
        
        order_pk AS order_pk,
        pk AS order_line_pk,
        order_id AS order_id,
        try_to_number(order_line_id) AS order_line_id,
        item_id,
        item_description,   -- for testing
        item_barcode,        -- for testing
        physical_origin_id,
        selling_location_id as line_selling_location_id,
        COALESCE(ext_allocatedtofuturesupply,0) AS allocated_to_future_supply,
        is_cancelled as line_is_cancelled,
        is_on_hold as line_is_on_hold,
        return_type,
        is_even_exchange,
        quantity,
        original_unit_price,
        unit_price,
        min_fulfillment_status_id as line_min_fulfillment_status_id,
        max_fulfillment_status_id as line_max_fulfillment_status_id,
        is_gift_card,
        ext_egcemail,
        delivery_method_id,
        CASE
            WHEN delivery_method_id IN ('ShipToAddress','ShipToStore') THEN 'ES'
            WHEN delivery_method_id = 'PickUpAtStore' THEN 'BOPIS'
        END AS fulfillment_bucket,
        order_line_sub_total,
        total_discount_on_item,
        cancelled_order_line_sub_total,
        cancelled_total_discounts,
        gift_card_value,
        parent_order_id,
        parent_order_line_id,
        parent_line_created_timestamp as parent_order_line_created_at_utc,    
        created_timestamp as created_at_utc,
        updated_timestamp as updated_at_utc,
        _fivetran_synced as _fivetran_synced_utc,
        _fivetran_deleted,


        -- add more fields

        -- est fields for reporting purposes

        convert_timezone('America/New_York',created_timestamp) as created_at,
        convert_timezone('America/New_York',updated_timestamp) as updated_at,
        convert_timezone('America/New_York',_fivetran_synced) as _fivetran_synced,

        convert_timezone('America/New_York',parent_line_created_timestamp) as parent_order_line_created_at,

        
        -- item id join (when there is no item id, but there is a barcode)
        case when coalesce(item_id,'') = '' and coalesce(item_barcode,'') != ''  
             then item_barcode
             else item_id
        end as item_id_join,


        -- ES Flag

        case when physical_origin_id regexp '^-?[0-9]+$' = 1 
             then true
             else false
        end as ent_selling_flag,


        -- Pick up Store
        replace(ext_storefirstname, 'Store ', '') as pickup_store,


        -- Line Fulfillment and Return Statuses (lets make a fulfillment status seed)

        case min_fulfillment_status_id
            when '1000' then 'Open'
            when '1000.500' then 'Resolve Hold'
            when '1500' then 'Back Ordered'
            when '2000'then 'Allocated'
            when '3000' then 'Released'
            when '3500' then 'In Process'
            when '3600' then 'Picked'
            when '3700' then 'Packed'
            when '7000' then 'Fulfilled'
            when '7000.100' then 'Ready For Pickup'
            when '7500' then 'Delivered'
            when '8000' then 'Pending Return'
            when '8500' then 'Returned' 
            when '9000' then 'Canceled'
            else case when try_to_number(min_fulfillment_status_id) > 9999 then '' else min_fulfillment_status_id end
        end as line_fulfill_status,


        -- these are for return orders
        -- did it this way, to align with what you see online
        -- we may want to combine this with the above, so one less field

        case min_fulfillment_status_id
            when '11000' then 'Pending Return'
            when '13000' then 'Pending Approval'
            when '15000' then 'Received Return'
            when '18000' then 'Returned'
            when '19000' then 'Return Canceled'
            else case when try_to_number(min_fulfillment_status_id) < 11000 then '' else min_fulfillment_status_id end
        end as line_return_status,


        -- order type group (to assist later logic and allow simple reporting filtering)

        case when min_fulfillment_status_id in ('1000','1000.500','1500','2000') then 'Open/Allocated'
            when  min_fulfillment_status_id in ('3000','3500','3600','3700') then 'Released'
            when  min_fulfillment_status_id in ('7000','7000.100','7500') then 'Fulfilled'
            when  min_fulfillment_status_id in ('8000','11000','13000') then 'Pending Return'    
            when  min_fulfillment_status_id in ('8500','15000','18000') then 'Returned'              
            when  min_fulfillment_status_id in ('9000','19000') then 'Canceled'
            else min_fulfillment_status_id
        end as line_fulfill_status_group,


        -- demand holding report statuses  (we should remove this and let PBI do it)
        /*
        CASE WHEN line_fulfill_status in ('Allocated') and allocated_to_future_supply = 1 
        THEN 'waitlist' 
        WHEN line_fulfill_status in ('Open', 'Resolve Hold','Back Ordered') 
                or (line_fulfill_status in ('Allocated') and allocated_to_future_supply = 0) 
            THEN 'other held'
        WHEN line_fulfill_status in ('Released','In Process')
                or (line_fulfill_status in ('Picked', 'Packed') and DELIVERY_METHOD_ID not in ('ShipToStore', 'PickUpAtStore')) 
            THEN 'sent to rp'
        WHEN line_fulfill_status = 'Canceled' 
            THEN 'cancelled'
        WHEN line_fulfill_status in ('Fulfilled','Ready For Pickup','Delivered') 
                or line_fulfill_status in ('Returned','Pending Return') 
                or (line_fulfill_status in ('Picked', 'Packed') and DELIVERY_METHOD_ID in ('ShipToStore', 'PickUpAtStore')) 
            THEN 'shipped' 
        WHEN line_return_status != '' then 'n/a'
        ELSE 'TBD' 
         
        END AS demand_holding_status,
        */


        -- flag for cancelled return lines (used in qty/dlr/cost logic later)
        -- (confirm the logic, is there more scenarios/different fields to use)
        -- what is the significance of the cancelled return
        case when return_type in ('Refund')  and is_cancelled = 1 then true else false end as is_cancelled_return_line,


        -- backorder line flag (lets confirm with business)
        --case when line_fulfill_status_group = 'Open/Allocated' and allocated_to_future_supply = 1
        case when min_fulfillment_status_id in ('1500','2000') and allocated_to_future_supply = 1
             then true
             else false 
        end as is_current_backorder,


        -- giftcard with email present flag (used later in logic)
        -- (what if give card and no email?)
        case when ext_egcemail is not null and is_gift_card = '1' 
             then true
             else false  
        end as is_gift_card_with_email,


        
        -- subtotals - discounts (used in amt and markdown logic)
        coalesce(order_line_sub_total, 0) 
        + coalesce(total_discount_on_item, 0) 
        + coalesce(cancelled_order_line_sub_total, 0) 
        + coalesce(cancelled_total_discounts, 0) as line_subtotal_net_discounts

        



    from  source

)

select * from renamed


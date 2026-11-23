{% snapshot snapshot__lkp_comp_ind %}

{{
    config(
      unique_key= 'pk',
      strategy= 'check',
      check_cols = ['ty_comp_ind_orig','ty_comp_ind_lly','ty_comp_ind_llly','ty_comp_ind_lllly']
    )
}}

-- this snapshot checks for any changes that occurred in the comp flags from the source
-- the first field is the original value coming from store_comp 
--    (this can be changed in the lkp for shifted calendar, so we look at an _orig field)
-- the other 3 are the special flags as needed (right now there are these flags for comparing to 2019, but could be added in the future)


SELECT * FROM {{ ref('lkp_comp_ind') }} 


{% endsnapshot %}
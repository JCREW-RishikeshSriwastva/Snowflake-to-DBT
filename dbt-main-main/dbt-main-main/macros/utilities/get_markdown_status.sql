{%- macro get_markdown_status(markdown_status_source_col, markdown_status_store_col, markdown_status_channel_col) -%}
        COALESCE(
            NULLIF({{ markdown_status_store_col }}, ''),
            {{ markdown_status_channel_col }}, 
            {{ markdown_status_source_col }} 
        )
{%- endmacro -%}

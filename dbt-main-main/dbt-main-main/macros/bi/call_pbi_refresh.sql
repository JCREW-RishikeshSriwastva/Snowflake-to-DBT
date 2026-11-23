{% macro call_pbi_refresh(workspace,dataset,tables) -%}

    {% set call_proc %}

        call edwdev.data.sp_pbi_refresh_request('{{ workspace }}','{{ dataset }}','{{ tables }}')

    {% endset %}

    {% do run_query(call_proc) %}

{% endmacro %}
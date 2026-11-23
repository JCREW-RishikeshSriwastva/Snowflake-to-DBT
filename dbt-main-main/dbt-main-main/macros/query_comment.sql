-- see full docs at https://docs.getdbt.com/docs/query-comment

{% macro query_comment(node) %}

  dbt {{ dbt_version }}: running {{ node.unique_id }} for target {{ target.name }} by user {{ target.user }}

{% endmacro %}

{#
    cast_float(expr)

    Cross-database float cast. ClickHouse uses Float64, others use double.
#}

{% macro cast_float(expr) %}
    {%- if target.type == 'clickhouse' -%}
        cast({{ expr }} as Float64)
    {%- else -%}
        cast({{ expr }} as double)
    {%- endif -%}
{% endmacro %}

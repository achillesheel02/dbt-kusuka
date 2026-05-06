{#
    strand_verify(relation_a, relation_b, join_key, compare_columns)

    Compare two relations column-by-column at every row.
    Returns a CTE with: join_key, column_name, val_a, val_b, smape, glyph, gap_class.

    Args:
        relation_a: ref('model_a') or source('schema', 'table_a')
        relation_b: ref('model_b') or source('schema', 'table_b')
        join_key: column to join on (string or list of strings)
        compare_columns: list of column names to compare

    Usage:
        {{ dbt_kusuka.strand_verify(
            relation_a=ref('stg_revenue_expected'),
            relation_b=ref('stg_revenue_observed'),
            join_key='id',
            compare_columns=['revenue', 'users', 'churn_rate']
        ) }}
#}

{% macro strand_verify(relation_a, relation_b, join_key, compare_columns) %}

{%- set join_keys = [join_key] if join_key is string else join_key -%}
{%- set join_parts = [] -%}
{%- set key_parts = [] -%}
{%- for k in join_keys -%}
    {%- do join_parts.append('a.' ~ k ~ ' = b.' ~ k) -%}
    {%- do key_parts.append('coalesce(a.' ~ k ~ ', b.' ~ k ~ ') as ' ~ k) -%}
{%- endfor -%}
{%- set join_clause = join_parts | join(' and ') -%}
{%- set key_select = key_parts | join(', ') -%}

{% for col in compare_columns %}
select
    {{ key_select }},
    '{{ col }}' as strand_column,
    {{ dbt_kusuka.cast_float('a.' ~ col) }} as val_a,
    {{ dbt_kusuka.cast_float('b.' ~ col) }} as val_b,
    {{ dbt_kusuka.strand_smape('a.' ~ col, 'b.' ~ col) }} as smape,
    {{ dbt_kusuka.strand_glyph('a.' ~ col, 'b.' ~ col) }} as glyph,
    case {{ dbt_kusuka.strand_glyph('a.' ~ col, 'b.' ~ col) }}
        when '.'  then 'null_both'
        when 'o'  then 'block_null'
        when '='  then 'exact'
        when '~'  then 'close'
        when 'X'  then 'diverged'
        when '>'  then 'systematic_over'
        when '<'  then 'systematic_under'
        else 'unknown'
    end as gap_class
from {{ relation_a }} a
full outer join {{ relation_b }} b
    on {{ join_clause }}
{% if not loop.last %}union all{% endif %}
{% endfor %}

{% endmacro %}

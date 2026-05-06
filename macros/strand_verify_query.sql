{#
    strand_verify_query(sql_a, sql_b, join_key, compare_columns)

    Like strand_verify but accepts raw SQL strings instead of relations.
    This lets you run ad-hoc convergence checks without materializing models.

    Args:
        sql_a: SQL string for Path A (e.g. "SELECT county, sum(x) as val FROM ...")
        sql_b: SQL string for Path B (independent recomputation)
        join_key: column(s) to join on (string or list)
        compare_columns: list of column names to compare

    Usage as run-operation:
        dbt run-operation strand_verify_query --args '{
            sql_a: "SELECT source_county as county, sum(positive_diagnoses) as u5_posdiag FROM dbt.chw_monthly_performance WHERE month = toDate(''2026-03-01'') GROUP BY source_county",
            sql_b: "SELECT county, count(*) as u5_posdiag FROM dbt.int_data_records WHERE visit_type = ''iccm_followup'' GROUP BY county",
            join_key: "county",
            compare_columns: ["u5_posdiag"]
        }'

    Usage in a model:
        {{ dbt_kusuka.strand_verify_query(
            sql_a="SELECT ...",
            sql_b="SELECT ...",
            join_key='county',
            compare_columns=['metric_1', 'metric_2']
        ) }}
#}

{% macro strand_verify_query(sql_a, sql_b, join_key, compare_columns) %}

{%- set join_keys = [join_key] if join_key is string else join_key -%}
{%- set join_parts = [] -%}
{%- set key_parts = [] -%}
{%- for k in join_keys -%}
    {%- do join_parts.append('a.' ~ k ~ ' = b.' ~ k) -%}
    {%- do key_parts.append('coalesce(a.' ~ k ~ ', b.' ~ k ~ ') as ' ~ k) -%}
{%- endfor -%}
{%- set join_clause = join_parts | join(' and ') -%}
{%- set key_select = key_parts | join(', ') -%}

with path_a as (
    {{ sql_a }}
),

path_b as (
    {{ sql_b }}
),

strand as (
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
    from path_a a
    full outer join path_b b
        on {{ join_clause }}
    {% if not loop.last %}union all{% endif %}
{% endfor %}
),

summary as (
    select
        count(*) as total_cells,
        count(case when glyph in ('=', '~') then 1 end) as converged,
        count(case when glyph = '.' then 1 end) as null_both,
        count(*) - count(case when glyph = '.' then 1 end) as applicable,
        round(
            100.0 * count(case when glyph in ('=', '~') then 1 end)
            / nullif(count(*) - count(case when glyph = '.' then 1 end), 0),
            1
        ) as convergence_pct,
        round(sqrt(sum(smape * smape)), 4) as frobenius_norm,
        round(
            sqrt(sum(smape * smape))
            / nullif(sqrt({{ dbt_kusuka.cast_float("count(*) - count(case when glyph = '.' then 1 end)") }}), 0),
            4
        ) as frobenius_normalised
    from strand
)

select
    s.*,
    sm.convergence_pct,
    sm.frobenius_norm,
    sm.frobenius_normalised,
    sm.total_cells,
    sm.converged,
    sm.applicable
from strand s
cross join summary sm
order by s.smape desc

{% endmacro %}

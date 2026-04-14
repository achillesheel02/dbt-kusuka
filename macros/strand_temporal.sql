{#
    strand_temporal(relation_a, relation_b, join_key, compare_columns, time_column, time_values)

    Computes Strand convergence at each time period, then derives dXi/dt.
    Shows whether the gap between two paths is growing, shrinking, or stable.

    Args:
        relation_a: ref('model_a') or source('schema', 'table_a')
        relation_b: ref('model_b') or source('schema', 'table_b')
        join_key: column(s) to join on (excluding time — time is joined automatically)
        compare_columns: list of column names to compare
        time_column: the time/period column present in both relations (e.g. 'month')
        time_values: list of time values to evaluate (e.g. ['2026-01-01', '2026-02-01', '2026-03-01'])

    Output per time period:
        time_period, total_cells, converged, convergence_pct,
        frobenius_norm, frobenius_normalised,
        prev_frobenius, d_xi_dt (positive = diverging, negative = converging)

    Usage:
        {{ dbt_kusuka.strand_temporal(
            relation_a=ref('fct_monthly_kpis'),
            relation_b=ref('fct_monthly_kpis_recomputed'),
            join_key='county',
            compare_columns=['hihts', 'active_chws', 'preg_reg'],
            time_column='month',
            time_values=["toDate('2026-01-01')", "toDate('2026-02-01')", "toDate('2026-03-01')"]
        ) }}
#}

{% macro strand_temporal(relation_a, relation_b, join_key, compare_columns, time_column, time_values) %}

{%- set join_keys = [join_key] if join_key is string else join_key -%}
{%- set all_join_keys = join_keys + [time_column] -%}
{%- set join_clause = all_join_keys | map('regex_replace', '(.*)', 'a.\\1 = b.\\1') | join(' and ') -%}
{%- set key_select = all_join_keys | map('regex_replace', '(.*)', 'coalesce(a.\\1, b.\\1) as \\1') | join(', ') -%}

with strand_all as (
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
    where coalesce(a.{{ time_column }}, b.{{ time_column }}) in (
        {{ time_values | join(', ') }}
    )
    {% if not loop.last %}union all{% endif %}
{% endfor %}
),

-- Summarise per time period
per_period as (
    select
        {{ time_column }} as time_period,
        count(*) as total_cells,
        count(case when glyph in ('=', '~') then 1 end) as converged,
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
        ) as frobenius_normalised,
        count(case when gap_class = 'diverged' then 1 end) as n_diverged,
        count(case when gap_class = 'block_null' then 1 end) as n_block_null
    from strand_all
    group by {{ time_column }}
),

-- Compute dXi/dt using lag
with_drift as (
    select
        time_period,
        total_cells,
        converged,
        applicable,
        convergence_pct,
        frobenius_norm,
        frobenius_normalised,
        n_diverged,
        n_block_null,
        lag(frobenius_normalised) over (order by time_period) as prev_frobenius,
        frobenius_normalised - lag(frobenius_normalised) over (order by time_period) as d_xi_dt,
        case
            when lag(frobenius_normalised) over (order by time_period) is null then 'baseline'
            when frobenius_normalised - lag(frobenius_normalised) over (order by time_period) > 0.01 then 'diverging'
            when frobenius_normalised - lag(frobenius_normalised) over (order by time_period) < -0.01 then 'converging'
            else 'stable'
        end as drift_signal
    from per_period
)

select * from with_drift
order by time_period

{% endmacro %}

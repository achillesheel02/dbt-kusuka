{#
    strand_summary(strand_cte)

    Takes the output of strand_verify and computes summary stats:
    total cells, converged count, convergence %, dominant glyph,
    Frobenius norm, gap class breakdown.

    Usage:
        with strand as (
            {{ dbt_kusuka.strand_verify(...) }}
        )
        select * from ({{ dbt_kusuka.strand_summary('strand') }})
#}

{% macro strand_summary(strand_cte) %}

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
        / nullif(sqrt(cast(count(*) - count(case when glyph = '.' then 1 end) as double)), 0),
        4
    ) as frobenius_normalised,
    -- Dominant glyph: most frequent non-null glyph
    (
        select glyph
        from {{ strand_cte }}
        where glyph not in ('.', 'o')
        group by glyph
        order by count(*) desc
        limit 1
    ) as dominant_glyph,
    -- Gap class counts
    count(case when gap_class = 'exact' then 1 end) as n_exact,
    count(case when gap_class = 'close' then 1 end) as n_close,
    count(case when gap_class = 'systematic_over' then 1 end) as n_over,
    count(case when gap_class = 'systematic_under' then 1 end) as n_under,
    count(case when gap_class = 'diverged' then 1 end) as n_diverged,
    count(case when gap_class = 'block_null' then 1 end) as n_block_null,
    count(case when gap_class = 'null_both' then 1 end) as n_null_both
from {{ strand_cte }}

{% endmacro %}

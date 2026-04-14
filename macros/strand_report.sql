{#
    strand_report(relation_a, relation_b, join_key, compare_columns)

    Full Strand report: per-cell matrix + summary row.
    Use as a model or in an ad-hoc query.

    Usage:
        -- As a model (models/strand_revenue_report.sql):
        {{ dbt_kusuka.strand_report(
            relation_a=ref('stg_revenue_expected'),
            relation_b=ref('stg_revenue_observed'),
            join_key='id',
            compare_columns=['revenue', 'users', 'churn_rate']
        ) }}
#}

{% macro strand_report(relation_a, relation_b, join_key, compare_columns) %}

with strand as (
    {{ dbt_kusuka.strand_verify(
        relation_a=relation_a,
        relation_b=relation_b,
        join_key=join_key,
        compare_columns=compare_columns
    ) }}
),

{%- set join_keys = [join_key] if join_key is string else join_key %}

gaps_only as (
    select
        {{ join_keys | join(', ') }},
        strand_column,
        val_a,
        val_b,
        smape,
        glyph,
        gap_class
    from strand
    where glyph not in ('=', '~', '.')
)

select * from gaps_only
order by smape desc

{% endmacro %}

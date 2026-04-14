{#
    kusuka_no_diverged — generic dbt test

    Asserts that no cells have diverged (glyph = 'X', SMAPE >= eps_fail).
    These are the hard failures — the values are far enough apart
    that something is structurally wrong.

    Usage in schema.yml:
        models:
          - name: fct_revenue
            tests:
              - dbt_kusuka.kusuka_no_diverged:
                  compare_model: ref('fct_revenue_recomputed')
                  join_key: id
                  compare_columns: ['revenue', 'users', 'churn_rate']
#}

{% test kusuka_no_diverged(model, compare_model, join_key, compare_columns) %}

with strand as (
    {{ dbt_kusuka.strand_verify(
        relation_a=model,
        relation_b=compare_model,
        join_key=join_key,
        compare_columns=compare_columns
    ) }}
)

select *
from strand
where glyph = 'X'

{% endtest %}

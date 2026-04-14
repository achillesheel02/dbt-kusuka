{#
    kusuka_converge — generic dbt test

    Asserts that two models converge above a threshold.
    Fails if convergence_pct drops below the threshold.

    Usage in schema.yml:
        models:
          - name: fct_revenue
            tests:
              - dbt_kusuka.kusuka_converge:
                  compare_model: ref('fct_revenue_recomputed')
                  join_key: id
                  compare_columns: ['revenue', 'users', 'churn_rate']
                  threshold: 90  # minimum convergence %

    The test returns rows that are BELOW threshold — dbt treats
    any returned rows as a failure.
#}

{% test kusuka_converge(model, compare_model, join_key, compare_columns, threshold=90) %}

with strand as (
    {{ dbt_kusuka.strand_verify(
        relation_a=model,
        relation_b=compare_model,
        join_key=join_key,
        compare_columns=compare_columns
    ) }}
),

summary as (
    {{ dbt_kusuka.strand_summary('strand') }}
)

select *
from summary
where convergence_pct < {{ threshold }}
   or convergence_pct is null

{% endtest %}

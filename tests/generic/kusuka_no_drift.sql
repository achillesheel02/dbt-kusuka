{#
    kusuka_no_drift — generic dbt test

    Asserts that convergence is not degrading over time.
    Fails if any period shows drift_signal = 'diverging'
    (Frobenius norm increasing by more than 0.01 between periods).

    Usage in schema.yml:
        models:
          - name: fct_monthly_kpis
            tests:
              - dbt_kusuka.kusuka_no_drift:
                  compare_model: ref('fct_monthly_kpis_recomputed')
                  join_key: county
                  compare_columns: ['hihts', 'active_chws']
                  time_column: month
                  time_values: ["toDate('2026-01-01')", "toDate('2026-02-01')", "toDate('2026-03-01')"]
#}

{% test kusuka_no_drift(model, compare_model, join_key, compare_columns, time_column, time_values) %}

with temporal as (
    {{ dbt_kusuka.strand_temporal(
        relation_a=model,
        relation_b=compare_model,
        join_key=join_key,
        compare_columns=compare_columns,
        time_column=time_column,
        time_values=time_values
    ) }}
)

select *
from temporal
where drift_signal = 'diverging'

{% endtest %}

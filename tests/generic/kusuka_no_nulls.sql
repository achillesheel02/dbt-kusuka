{#
    kusuka_no_nulls — generic dbt test

    Asserts that no one-sided nulls exist between two models.
    Block nulls (one path has data, the other doesn't) are the
    most common data quality issue Strand catches.

    Returns rows where glyph = 'o' (one-sided null).

    Usage in schema.yml:
        models:
          - name: fct_revenue
            tests:
              - dbt_kusuka.kusuka_no_nulls:
                  compare_model: ref('fct_revenue_recomputed')
                  join_key: id
                  compare_columns: ['revenue', 'users', 'churn_rate']
                  max_nulls: 0  # allow zero one-sided nulls
#}

{% test kusuka_no_nulls(model, compare_model, join_key, compare_columns, max_nulls=0) %}

with strand as (
    {{ dbt_kusuka.strand_verify(
        relation_a=model,
        relation_b=compare_model,
        join_key=join_key,
        compare_columns=compare_columns
    ) }}
),

null_rows as (
    select *
    from strand
    where glyph = 'o'
)

-- Fail if count exceeds max_nulls
select 1 as failure
from null_rows
having count(*) > {{ max_nulls }}

{% endtest %}

# dbt_kusuka

Dual-path convergence testing for dbt. Compare any two data paths — models, queries, pipeline stages — and know exactly **where** they disagree, **how much**, and **what kind** of fix is needed.

Not anomaly detection. Convergence testing.

## Install

```yaml
# packages.yml
packages:
  - git: "https://github.com/achillesheel02/dbt-kusuka.git"
    revision: v0.1.0
```

```bash
dbt deps
```

## Quick start

Compare two models column-by-column:

```sql
-- models/strand_revenue_check.sql
{{ dbt_kusuka.strand_verify(
    relation_a=ref('fct_revenue'),
    relation_b=ref('fct_revenue_recomputed'),
    join_key='id',
    compare_columns=['revenue', 'users', 'churn_rate']
) }}
```

Or compare raw SQL without materializing anything:

```sql
{{ dbt_kusuka.strand_verify_query(
    sql_a="SELECT region, sum(revenue) as rev FROM schema.sales GROUP BY region",
    sql_b="SELECT region, sum(amount) as rev FROM schema.invoices GROUP BY region",
    join_key='region',
    compare_columns=['rev']
) }}
```

## Output

Every cell gets a convergence glyph:

| Glyph | Meaning | SMAPE range |
|-------|---------|-------------|
| `=` | Exact match | < 0.5% |
| `~` | Close enough | < 2.5% |
| `>` | Path A systematically higher | 2.5% - 12.5% |
| `<` | Path A systematically lower | 2.5% - 12.5% |
| `X` | Diverged | >= 12.5% |
| `.` | Both null | — |
| `o` | One-sided null | — |

Plus per-row: `val_a`, `val_b`, `smape`, `gap_class`.

## Macros

| Macro | Purpose |
|-------|---------|
| `strand_verify` | Compare two relations column-by-column |
| `strand_verify_query` | Compare two raw SQL queries (no models needed) |
| `strand_temporal` | Convergence across time periods + dXi/dt drift detection |
| `strand_report` | Gaps-only filtered output |
| `strand_summary` | Frobenius norm, convergence %, gap class counts |
| `strand_glyph` | Single-cell glyph assignment |
| `strand_smape` | Symmetric Mean Absolute Percentage Error |
| `cast_float` | Cross-database float cast |

## Generic tests

Add to your `schema.yml`:

```yaml
models:
  - name: fct_revenue
    tests:
      # Fail if convergence drops below 90%
      - dbt_kusuka.kusuka_converge:
          compare_model: ref('fct_revenue_recomputed')
          join_key: id
          compare_columns: ['revenue', 'users']
          threshold: 90

      # Fail if any cell is fully diverged
      - dbt_kusuka.kusuka_no_diverged:
          compare_model: ref('fct_revenue_recomputed')
          join_key: id
          compare_columns: ['revenue', 'users']

      # Fail if one-sided nulls exist
      - dbt_kusuka.kusuka_no_nulls:
          compare_model: ref('fct_revenue_recomputed')
          join_key: id
          compare_columns: ['revenue', 'users']

      # Fail if convergence is degrading over time
      - dbt_kusuka.kusuka_no_drift:
          compare_model: ref('fct_revenue_recomputed')
          join_key: region
          compare_columns: ['revenue', 'users']
          time_column: month
          time_values: ["'2026-01-01'", "'2026-02-01'", "'2026-03-01'"]
```

## Temporal drift

Track whether your pipeline is converging or diverging over time:

```sql
{{ dbt_kusuka.strand_temporal(
    relation_a=ref('monthly_kpis'),
    relation_b=ref('monthly_kpis_v2'),
    join_key='county',
    compare_columns=['active_chws', 'hihts', 'preg_reg'],
    time_column='month',
    time_values=["'2026-01-01'", "'2026-02-01'", "'2026-03-01'"]
) }}
```

Returns per period: `convergence_pct`, `frobenius_norm`, `d_xi_dt`, and `drift_signal` (`converging`, `stable`, or `diverging`).

## Configuration

Thresholds are configurable via dbt vars:

```yaml
# dbt_project.yml
vars:
  kusuka_eps_converge: 0.005   # = threshold (SMAPE)
  kusuka_eps_warn: 0.025       # ~ threshold
  kusuka_eps_fail: 0.125       # X threshold
  kusuka_eps_zero: 0.000000001 # numerical zero
```

## Warehouse support

PostgreSQL, ClickHouse, BigQuery, Snowflake, DuckDB, Redshift. Cross-database type casting handled by `cast_float`.

## Theory

Based on the Convergence Identity Framework (CIF). Two independent paths measuring the same system should agree. When they don't, the gap is structured — it tells you what's wrong and what kind of fix to apply.

- **block_null**: one path has data, the other doesn't → source/ingestion issue
- **systematic_over/under**: consistent directional bias → formula or definition mismatch
- **diverged**: large disagreement → structural break
- **close**: minor rounding or timing differences → usually acceptable

The Frobenius norm of the SMAPE matrix gives a single number for overall pipeline health. Track it over time with `strand_temporal` to catch drift before it compounds.

Learn more: [thexi.dev/kusuka](https://thexi.dev/kusuka)

## License

Apache 2.0

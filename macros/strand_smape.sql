{#
    strand_smape(val_a, val_b)

    Returns the SMAPE (Symmetric Mean Absolute Percentage Error) for two values.
    Returns null if both values are null, 1.0 if one is null.
    Range: [0, 2] but capped at 1.0 for Strand purposes.
#}

{% macro strand_smape(val_a, val_b) %}
    case
        when ({{ val_a }} is null) and ({{ val_b }} is null)
            then null
        when ({{ val_a }} is null) or ({{ val_b }} is null)
            then 1.0
        when abs({{ dbt_kusuka.cast_float(val_a) }}) + abs({{ dbt_kusuka.cast_float(val_b) }}) < {{ var('kusuka_eps_zero') }}
            then 0.0
        else least(
            2.0 * abs({{ dbt_kusuka.cast_float(val_a) }} - {{ dbt_kusuka.cast_float(val_b) }})
            / nullif(abs({{ dbt_kusuka.cast_float(val_a) }}) + abs({{ dbt_kusuka.cast_float(val_b) }}), 0),
            1.0
        )
    end
{% endmacro %}

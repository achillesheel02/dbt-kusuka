{#
    strand_glyph(val_a, val_b)

    Returns the Strand convergence glyph for a single cell.
    Pure SQL — no API dependency. Works on any warehouse.

    Glyphs:
      =  exact match (SMAPE < eps_converge)
      ~  close (SMAPE < eps_warn)
      >  path_a systematically higher
      <  path_a systematically lower
      X  diverged (SMAPE >= eps_fail)
      .  both null
      o  one-sided null
#}

{% macro strand_glyph(val_a, val_b) %}
    case
        when ({{ val_a }} is null) and ({{ val_b }} is null)
            then '.'
        when ({{ val_a }} is null) or ({{ val_b }} is null)
            then 'o'
        when abs({{ val_a }}) + abs({{ val_b }}) < {{ var('kusuka_eps_zero') }}
            then '='
        when 2.0 * abs({{ dbt_kusuka.cast_float(val_a) }} - {{ dbt_kusuka.cast_float(val_b) }})
             / nullif(abs({{ dbt_kusuka.cast_float(val_a) }}) + abs({{ dbt_kusuka.cast_float(val_b) }}), 0)
             < {{ var('kusuka_eps_converge') }}
            then '='
        when 2.0 * abs({{ dbt_kusuka.cast_float(val_a) }} - {{ dbt_kusuka.cast_float(val_b) }})
             / nullif(abs({{ dbt_kusuka.cast_float(val_a) }}) + abs({{ dbt_kusuka.cast_float(val_b) }}), 0)
             < {{ var('kusuka_eps_warn') }}
            then '~'
        when 2.0 * abs({{ dbt_kusuka.cast_float(val_a) }} - {{ dbt_kusuka.cast_float(val_b) }})
             / nullif(abs({{ dbt_kusuka.cast_float(val_a) }}) + abs({{ dbt_kusuka.cast_float(val_b) }}), 0)
             >= {{ var('kusuka_eps_fail') }}
            then 'X'
        when {{ dbt_kusuka.cast_float(val_a) }} > {{ dbt_kusuka.cast_float(val_b) }}
            then '>'
        else '<'
    end
{% endmacro %}

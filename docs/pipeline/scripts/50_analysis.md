# `50_analysis.R`

The derived analyses. The QIIME2 ANCOM-BC2 contrast remains in `da_qiime`; this file derives
design, community and robustness summaries from the published tables rather than recalculating
that contrast:

- `design_balance` — observations, independent units, libraries, plots and cores per design level;
- `power_mde` — analytic power from imported ANCOM-BC2 natural-log LFC standard errors;
- `spatial_structure` — spatial structure and label-swap nulls retaining the field's run structure;
- `beta_partition` — RDA variance partitioning for date, block and practice;
- `indicator_species` — IndVal.g indicators, a separate abundance-and-faithfulness question;
- `da_sensitivity` — the imported QIIME2 pseudo-count sensitivity verdicts;
- `soil_correlations` — pooled and adjusted soil–diversity correlations with q-values.

The file is not wrapped in `try()`: an unexpected analysis failure stops the run. The `analysis`
stage additionally rejects an unexpectedly empty required result; spatial and soil screens are
explicitly optional when their inputs are unavailable.

What each analysis means and how to read its table is documented in {doc}`../analysis`.

## Functions

| function | what it does |
| --- | --- |
| `unit_abundance(tb, amp, ...)` | the unit-by-genus matrix used by the separate RDA/spatial/indicator analyses |
| `an_design_balance(tb)` | `design_balance`: observation counts per level of practice, crop, date and block |
| `an_power(tb, pars)` | `power_mde`: analytic configured-target (default 80%) minimum detectable effects and power curves from ANCOM-BC2 SEs; no simulation or refit |
| `an_spatial(tb, pars)` | `spatial_structure`: residual-RDA spatial statistics and label-swap nulls |
| `an_partition(tb, pars)` | `beta_partition`: RDA variance partitioning under free, within-block and within-date permutations |
| `an_indicators(tb, pars)` | `indicator_species`: IndVal.g per genus and practice, published down to p ≤ 0.20 |
| `an_sensitivity(tb)` | `da_sensitivity`: reshapes QIIME2's imported pseudo-count sensitivity rows; non-estimable rows are audit-only |
| `an_soil_correlations(tb)` | `soil_correlations`: pooled and adjusted Spearman correlations with a BH q per family |

The permutation and transformation helpers (`an_run_swap_null`, `rda_farming_f`,
`an_transform_mat`, `an_partition_one`, `an_spatial_one`) remain in this file.

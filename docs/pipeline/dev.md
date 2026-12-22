# Review aids (`dev/`)

`pipeline/dev/` holds maintained probes and audits. Nothing in the pipeline sources them, and the
workflow never reads this folder. They print results; they do not gate the build.

```console
Rscript dev/fig_audit.R [name pattern]          # rebuild every figure, save nothing
Rscript dev/paren_balance.py FILE...            # comment/string-aware bracket check for R files
Rscript dev/probe_fieldmeta.R                   # field-map, layout and sequencing-run readers
Rscript dev/probe_analysis.R [n_perm]           # current 50_analysis.R tables from ../out
Rscript dev/probe_indicators.R [n_perm]         # the indicator run on its own
Rscript dev/seasonality.R                       # seasonal checks and imported DA rows
```

**`fig_audit.R`** rebuilds figures without saving PNGs and reports empty layers, missing legend
keys, empty facets, NaN values and ggplot warnings. The checks live in `v_audit()` in
`plots_theme.R`; the exit status is always zero because this is a review aid.

**`paren_balance.py`** is a pre-flight for edits to R scripts with long string literals.

**The analysis probes** distinguish an analysis that was never computed from one whose result is
empty. `probe_analysis.R` reads the published tables, including `da_qiime`, and prints the
analytic `power_mde` and imported `da_sensitivity` tables. It does not run simulations or refit
the upstream ANCOM-BC2 model.

**`seasonality.R`** retains the separate seasonal alpha/beta review calculations. Its DA section
only prints imported QIIME2 ANCOM-BC2 rows; it does not publish or replace the pipeline contrast.

Other `scratch_*.R` files are one-off raw-data probes and are not part of the published analysis.

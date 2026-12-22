# Pipeline scripts

The number in a file name is the stage it belongs to and the folder it writes to: the
`20_*` scripts work on beta diversity and write to `plots/20_beta/`.

One design decision worth knowing before reading any of them: `50_analysis.R` is not
wrapped in `try()`. An analysis that fails stops the run, because a table that was never
computed and a table whose result is empty look identical in a dashboard, and that
equivalence is the bug this pipeline keeps having to unlearn.

```{toctree}
---
caption: Scripts
maxdepth: 1
---

scripts/stage
scripts/text
scripts/10_load
scripts/30_tables
scripts/40_fieldmeta
scripts/50_analysis
scripts/60_soil
scripts/plots_theme
scripts/00_overview
scripts/10_alpha
scripts/20_beta
scripts/30_taxonomy
scripts/40_da
scripts/make_plots
scripts/70_dictionary
scripts/composition
scripts/faprotax
```

| script | what it does |
| --- | --- |
| [`stage.R`](scripts/stage.md) | the R code of each workflow stage (`tables`, `analysis`, `run_info`, `figures`, `publish`). |
| [`text.R`](scripts/text.md) | the one set of prose formatters every published string goes through (`fmt_num()`, `fmt_pct()`, `fmt_flat()`, ...). |
| [`10_load.R`](scripts/10_load.md) | readers for the QIIME2 outputs (biom inside `.qza`, taxonomy, PCoA, distances, rarefaction CSVs) and the metadata. |
| [`30_tables.R`](scripts/30_tables.md) | builds the published tables from the loaded QIIME2 data and imported ANCOM-BC2 results. |
| [`40_fieldmeta.R`](scripts/40_fieldmeta.md) | the field sheets: parcel history and position, practice runs, the sequencing-run lab table, and the parcel/run columns added to `samples`. |
| [`50_analysis.R`](scripts/50_analysis.md) | design balance, analytic ANCOM-BC2 power/MDE, beta partitioning, spatial structure, indicator species and imported sensitivity results. |
| [`60_soil.R`](scripts/60_soil.md) | the two soil lab spreadsheets: moisture and ash per soil sample, and ICP-MS elements as delivered, with the reasons for the rows the workbook lists as missing. |
| [`plots_theme.R`](scripts/plots_theme.md) | the figure machinery the sections share: farm colours, `v_save()` (which writes a PNG plus its manifest row, capturing ggplot's render warnings), and `v_audit()`. |
| [`00_overview.R`](scripts/00_overview.md) | methods flow, read flow, parcel layout, depth histogram, sample counts. |
| [`10_alpha.R`](scripts/10_alpha.md) | alpha by practice / date / crop / block, rarefaction, per-variable test results. |
| [`20_beta.R`](scripts/20_beta.md) | PCoA per distance and unit, barplot distances, within/between distances, the practice-label null. |
| [`30_taxonomy.R`](scripts/30_taxonomy.md) | phylum and family stacked areas, top-genus bars, genus heat, the top-20 panel, practice contrasts. |
| [`40_da.R`](scripts/40_da.md) | ANCOM-BC2 volcano and effect figures plus the separate indicator species analysis; the dashboard reads the power and sensitivity tables published by `50_analysis.R`. |
| [`make_plots.R`](scripts/make_plots.md) | drives the sections and writes `plot_manifest`. A figure function that dies part-way leaves a `FUNCTION_<name>` row of its own, so a run with a missing section cannot read as a run with fewer figures. |
| [`70_dictionary.R`](scripts/70_dictionary.md) | the data dictionary text, plus the parts generated from the tables themselves. |
| [`composition.R`](scripts/composition.md) | standalone: one pie of the composition per library plus one pooled, at any rank. |
| [`faprotax.R`](scripts/faprotax.md) | standalone: FAPROTAX-mapper functional annotation of the 16S libraries. |

`dev/` holds review aids - figure audits and analysis probes - and is documented in
{doc}`dev`. Nothing in the pipeline sources `dev/`.

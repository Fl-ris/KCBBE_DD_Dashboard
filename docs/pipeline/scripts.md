# Pipeline scripts

The pipeline is organised by responsibility rather than by numbered step files. `run.R` dispatches
the workflow stages, `R/` contains the shared modules, and `faprotax.R` remains a standalone
optional analysis. Published figure directory names such as `plots/20_beta/` are compatibility
contracts and therefore keep their existing names.

One design decision worth knowing before reading the modules: `R/analyses.R` is not wrapped in
`try()`. An analysis that fails stops the run, because a table that was never computed and a table
whose result is empty look identical in a dashboard, and that equivalence is the bug this pipeline
keeps having to unlearn.

```{toctree}
---
caption: Scripts
maxdepth: 1
---

scripts/run
scripts/common
scripts/inputs
scripts/tables
scripts/analyses
scripts/figures
scripts/figure_sections
scripts/database
scripts/faprotax
```

| module | what it does |
| --- | --- |
| [`run.R`](scripts/run.md) | workflow-stage dispatch: `tables`, `analysis`, `run_info`, `figures`, `composition` and `publish`. |
| [`common.R`](scripts/common.md) | shared fallback and prose formatters (`fmt_num()`, `fmt_flat()`, `fmt_lab()`, ...). |
| [`inputs.R`](scripts/inputs.md) | QIIME2, sample-metadata, field/sequencing and soil-workbook readers. |
| [`tables.R`](scripts/tables.md) | builds the published source tables from QIIME2 artifacts and imported ANCOM-BC2 results. |
| [`analyses.R`](scripts/analyses.md) | design balance, beta partitioning, indicators, sensitivity projection and soil correlations. |
| [`figures.R`](scripts/figures.md) | shared figure theme, scales, audit machinery and the `make_plots()` driver. |
| [`figure_sections.R`](scripts/figure_sections.md) | overview, alpha, beta, taxonomy, differential-abundance and composition figures. |
| [`database.R`](scripts/database.md) | data-dictionary construction and normalized SQLite publication. |
| [`faprotax.R`](scripts/faprotax.md) | standalone FAPROTAX-mapper functional annotation of the 16S libraries. |

`dev/` holds review aids—figure audits and analysis probes—and is documented in {doc}`dev`.
Nothing in the pipeline sources `dev/`.

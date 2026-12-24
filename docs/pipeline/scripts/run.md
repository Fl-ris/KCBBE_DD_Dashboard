# `pipeline/run.R`

The R code of each workflow stage (`tables`, `analysis`, `run_info`, `figures`, `composition`, `publish`). The
Snakefile passes paths and settings as environment variables resolved from `pipeline/config.yaml`:

```console
Rscript pipeline/run.R <tables|analysis|run_info|figures|composition|publish>
```

It sources {doc}`common`, {doc}`inputs`, {doc}`tables`, {doc}`database` and
{doc}`analyses`; the figures stage additionally sources {doc}`figures` and
{doc}`figure_sections`, while composition sources {doc}`figure_sections`.
`read_out()` re-reads published CSVs and normalises ISO dates back to text. `write_out()` writes
header-only placeholders for explicitly optional unavailable tables and refuses an unexpectedly
empty required table.

## tables

Normalises and requires the QIIME2 paths, reads the step-10 diversity summary and metadata, and
sweeps `out/` of CSVs not on the `KEEP` list. `run_tables()` builds the source tables, including
the imported `da_qiime` ANCOM-BC2 results; field and soil sheets are added to `samples` through
`add_unit_position()`. The stage also writes the optional PICRUSt2 summary tables.

## analysis

Reads the published tables and runs the current derived analyses in {doc}`analyses`, with
`ANALYSIS_PERM` from the environment. `da_sensitivity` only reshapes QIIME2's pseudo-count
verdicts into the CSV compatibility projection; no analytic-power table is published by default. Field/soil-dependent screens are optional when their
inputs are absent; an unexpected empty required result stops the stage.

## run_info

`build_run_info()` (from {doc}`tables`) assembles provenance and design caveats. The stage
appends permutation settings, the indicator threshold and display rank, and the field-sheet
missing-column report. Repeated, empty or missing settings and values abort the
build.

## figures

Sources {doc}`figures` and {doc}`figure_sections`, reads every published table, runs
`make_plots()`, and writes `plot_manifest.csv`. The composition stage calls
`run_composition()` from {doc}`figure_sections`.

## publish

Builds the data dictionary ({doc}`database`) and the normalized SQLite database. `DB/database.sql`
is the single source of truth for the structure: it is executed with `PRAGMA foreign_keys = ON`,
normalized facts are appended with `dbAppendTable` (which checks column names), and compatibility
views are created. A schema drift fails the build. Abundance scopes are derived through views;
the dictionary is synchronized with the actual SQLite catalogue and CSV-only sidecars. A final
`PRAGMA foreign_key_check`, `VACUUM`, and atomic rename protect the published database.

## composition

`run_composition()` is the separate composition rule's entry point. It reads
`out/taxa_abundance.csv` and `out/samples.csv`, and writes the pies and long table under
`plots/composition/`; it does not refit a model.

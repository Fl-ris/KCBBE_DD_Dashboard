# `stage.R`

The R code of each workflow stage (`tables`, `analysis`, `run_info`, `figures`, `publish`). The
Snakefile passes paths and settings as environment variables resolved from `pipeline/config.yaml`:

```console
Rscript pipeline/stage.R <tables|analysis|run_info|figures|publish>
```

It sources {doc}`text`, {doc}`10_load`, {doc}`30_tables`, {doc}`70_dictionary`,
{doc}`40_fieldmeta`, {doc}`60_soil` and {doc}`50_analysis`, then works on the requested stage.
`read_out()` re-reads published CSVs and normalises ISO dates back to text. `write_out()` writes
header-only placeholders for explicitly optional unavailable tables and refuses an unexpectedly
empty required table.

## tables

Normalises and requires the QIIME2 paths, reads the step-10 diversity summary and metadata, and
sweeps `out/` of CSVs not on the `KEEP` list. `run_tables()` builds the source tables, including
the imported `da_qiime` ANCOM-BC2 results; field and soil sheets are added to `samples` through
`add_unit_position()`. The stage also writes the optional PICRUSt2 summary tables.

## analysis

Reads the published tables and runs the current derived analyses in {doc}`50_analysis`, with
`ANALYSIS_PERM` from the environment. `da_sensitivity` only reshapes QIIME2's pseudo-count
verdicts into the CSV compatibility projection; no analytic-power table is published by default. Field/soil-dependent screens are optional when their
inputs are absent; an unexpected empty required result stops the stage.

## run_info

`build_run_info()` (from {doc}`30_tables`) assembles provenance and design caveats. The stage
appends permutation settings, the indicator threshold and display rank, and the field-sheet
missing-column report. Repeated, empty or missing settings and values abort the
build.

## figures

Sources `plots_theme.R`, the five figure sections and `make_plots.R`, reads every published
table, runs `make_plots()`, and writes `plot_manifest.csv`.

## publish

Builds the data dictionary ({doc}`70_dictionary`) and the normalized SQLite database. `DB/database.sql`
is the single source of truth for the structure: it is executed with `PRAGMA foreign_keys = ON`,
normalized facts are appended with `dbAppendTable` (which checks column names), and compatibility
views are created. A schema drift fails the build. Abundance scopes are derived through views;
the dictionary is synchronized with the actual SQLite catalogue and CSV-only sidecars. A final
`PRAGMA foreign_key_check`, `VACUUM`, and atomic rename protect the published database.

# Workflow stages

The workflow is `pipeline/Snakefile` + `pipeline/run.R` + `pipeline/config.yaml`. Each
rule runs one stage of `run.R` (`Rscript pipeline/run.R <stage>`), with paths and
settings handed in as environment variables resolved from `config.yaml`.

```{mermaid}
flowchart TD
    Q["QIIME2 results and logs (main dataset)"]
    FQ["QIIME2 results and logs (functional_dataset)"]
    M["sample_metadata.tsv"]
    FS["field sheets: plot map, practice runs, sequencing-run sheet"]
    CFG["config.yaml and the pipeline scripts"]

    T["tables: source and metadata CSVs"]
    A["analysis: derived analyses and sensitivity projection"]
    RI["run_info: out/run_info.csv"]
    FG["figures: plots/ and out/plot_manifest.csv"]
    PB["publish: out/database.db and out/data_dictionary.csv"]

    Q --> T
    M --> T
    FS --> T
    CFG --> T
    T --> A
    T --> RI
    A --> RI
    T --> FG
    A --> FG
    T --> PB
    RI --> PB
    FG --> PB

    T --> COMP["composition (standalone rule): plots/composition/"]
    FG --> COMP
    T --> FP["faprotax (standalone rule): out/faprotax_groups.csv, out/faprotax_coverage.csv"]
    Q --> FP
```

| rule | run.R | writes |
| --- | --- | --- |
| `tables` | builds every source table, the three field-sheet tables and the two soil tables | source, field, soil and optional PICRUSt2 CSVs in `out/` |
| `analysis` | the derived analyses and QIIME2 sensitivity projection | `out/{design_balance,beta_partition,indicator_species,da_sensitivity,soil_correlations}.csv` |
| `run_info` | assembles the run record from the tables, the field sheets and the soil sheets | `out/run_info.csv` |
| `figures` | the five figure sections | `plots/<section>/*.png`, `out/plot_manifest.csv` |
| `publish` | the data dictionary and the SQLite database (schema from `DB/database.sql`) | `out/data_dictionary.csv`, `out/database.db` |
| `composition`, `faprotax` | the standalone scripts, now with explicit dependencies | `plots/composition/*`, `out/faprotax_*.csv` |

## tables

Reads the QIIME2 outputs and the metadata, then sweeps `out/` of every CSV that is not on
the keep-list (`KEEP` in `run.R`) so a previous design's tables cannot leak downstream.
`run_tables()` in `R/tables.R` builds the source tables, including the imported
`da_qiime` ANCOM-BC2 results. The field sheets and two soil lab spreadsheets ride along
in the same stage because `samples.csv` is published with the parcel columns
`add_unit_position()` derives from `plot_position`. The stage also writes the optional
`picrust2_summary` and `picrust2_nsti` tables. An unavailable optional source produces a header-only CSV with the table's
schema; `read_out()` turns that back into an unavailable table. An unexpectedly empty required
table stops the stage instead of publishing a placeholder.

The 16S species rows of `taxa_abundance` mirror the genus rows and nothing reads them, so
they are dropped on the way out.

## analysis

Reads the published tables and the two soil tables, and runs the derived analyses (`R/analyses.R`)
with the permutation settings from `config.yaml`. `da_sensitivity` is a CSV projection of the same
QIIME2 rows exposed by the SQL compatibility view; it does not refit a model. An analysis that
produces nothing stops the run: a table that was never computed and a table whose result is empty
look identical in a dashboard. The soil screen is the explicit optional exception and is skipped
when its workbooks are unavailable. The exploratory spatial review is not a default output. See
{doc}`scripts/analyses` and {doc}`analysis`.

## run_info

Assembles the run record from the tables, the metadata and the field sheets, plus the
rows a viewer has to respect: the permutation settings, the missing-column report from the field sheets
(recomputed rather than read back, because a table read from CSV cannot carry it), and the
`caution_*` rows describing the design's limits. Repeated or empty keys abort the build
rather than publish a run record that cannot be read.

## figures

Sources `R/figures.R` and `R/figure_sections.R` (the five published sections `00_overview`,
`10_alpha`, `20_beta`, `30_taxonomy`, `40_da`), runs `make_plots()`, and writes every PNG plus
`plot_manifest.csv` - folder, title, caption, source tables, the ggplot render warnings,
and whether the figure wrote. See {doc}`figures`.

## publish

Builds the data dictionary (`build_dictionary()` in `R/database.R`) and the normalized SQLite
database: `DB/database.sql` is executed first (with `PRAGMA foreign_keys = ON`), normalized facts
are appended, and compatibility views are created. A fact whose columns stopped matching the
schema fails here rather than drifting. The build writes to a `.building` temp file, checks
`PRAGMA foreign_key_check`, synchronizes the dictionary with the actual catalogue and CSV-only
sidecars, and renames atomically. Abundance scopes are derived through views rather than stored
as polymorphic wide facts.
See {doc}`../database/schema`.

## The standalone scripts

`composition` and `faprotax` have explicit rules in the Snakefile. `composition` calls
`run_composition()` from `R/figure_sections.R` through `run.R`; it is in the default build
(`rule all`) and redraws after the figure rule because
it lists the manifest as input. `faprotax` reads `samples.csv` plus the 16S feature table and
taxonomy, and is included only when its external mapper checkout is complete.

> **Note.** The tables sweep deletes `out/*.csv` it does not produce itself; its
> keep-list (`KEEP` in `run.R`) includes the FAPROTAX and PICRUSt2 summary tables,
> so the standalone rules can run in any order relative to the tables stage. When FAPROTAX
> is disabled, the tables stage explicitly removes stale FAPROTAX CSV and plot outputs.

## The functional-dataset fallback

`picrust2_abundance`, `da_functional` and `picrust2_summary` are built by the tables stage
from step 12/12b outputs. The main dataset may not have run those steps (the full run has
not), so the builders read the main dataset first and fall back to the dataset named by
`functional_dataset` in `config.yaml` (now `strat16`, a 16S-only stratified subset of the
full run); `picrust2_summary` carries a `source_dataset` column saying where the rows came
from. When the full run grows its own picrust2 output it takes over without a config
change.

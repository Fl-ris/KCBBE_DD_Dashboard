# The pipeline–dashboard contract

The two repos have one interface: the published output of the pipeline. The dashboard
reads it and never writes to the pipeline checkout; it never recomputes a model — a rerun
of the pipeline is all the app ever needs. This page is what the dashboard reads, how it
finds it, and what breaks when either side changes.

## What the dashboard reads

| file | read by | notes |
| --- | --- | --- |
| `pipeline/out/database.db` | `sql()` (dbplyr/RSQLite) | every table and view except the CSVs below; the connection is kept for the session and re-opened whenever the file is replaced |
| `pipeline/out/faprotax_groups.csv`, `faprotax_coverage.csv` | the Functional analysis tab | not in the database; written by `pipeline/faprotax.R` |
| `pipeline/out/picrust2_abundance.csv`, `picrust2_summary.csv`, `da_functional.csv` | the PICRUSt2 sub-tab | not in the database; the rows come from `functional_dataset` (strat16) until the full run has step 12 |
| `pipeline/out/step_summaries.csv` | the QC step log | read directly by `step_log()`; the database also carries the normalized/source summary facts where applicable |
| `pipeline/plots/composition/composition.csv` | the composition pies | written by `pipeline/run.R composition` (`R/figure_sections.R`), read once per session |
| `pipeline/empress/out/<amplicon>/` (ASV table, taxonomy, phylogeny) | the tree and the Sankey flows | written by `pipeline/empress/run.sh`; a missing file stops the figure with the script's name in the message |

The database side of the contract — tables, keys, indexes, views — is
{doc}`schema`.

## How the checkout is found

`pipe_root()` in `inst/utils.R` walks up to six levels from each candidate root — the
`KCBBE_DIR` environment variable, the current project (`here`), the working directory,
the installed package — and at each level checks the directory itself and a sibling named
`KCBBE_Datadashboard`, for a `pipeline/out/database.db`. The first hit wins and is cached
for the session. With no hit the app stops with a message naming what it looked for,
rather than showing an empty tab.

## What breaks when things change

- **Pipeline side, schema drift**: the publish stage executes `DB/database.sql` and
  appends normalized facts with `dbAppendTable`, which checks column names — a fact whose columns
  stopped matching the schema fails the pipeline run rather than drift. Compatibility views and
  the dictionary are rebuilt from that schema, so a column change and a `DB/database.sql` change
  live in the same commit.
- **Dashboard side, renamed columns**: the figure functions' SQL names columns directly,
  so a renamed or dropped column breaks the queries that use it at runtime — the error
  names the table, but the tab is down until the dashboard catches up. The Browse database
  tab survives renames: it builds its SQL only from names the database itself lists.
- **Identity exceptions**: libraries with `in_pipeline = 0` can have no sample row, and soil-only
  samples can have no sequencing library or sampling unit. A field sample is shared by amplicons,
  while a library key is `(amplicon, sample_id)`. Use the normalized keys and compatibility views;
  do not join a library to `sample` on `sample_id` alone.
- **Optional sequencing metadata**: a missing sequencing workbook produces a header-only
  `libraries.csv`. The normalized library facts from `samples.csv` remain available to the
  `samples` view, while `libraries` is empty through `seq_sheet_available`; the SQL view and CSV
  placeholder therefore have the same row contract.
- **New tables/views**: a table or view the pipeline starts publishing reaches the dashboard's
  Browse database tab by itself (the catalogue reads the database), but a figure over it is
  dashboard code. CSV-only sidecars must be listed here explicitly.

# Running the pipeline

Reads the QIIME2 pipeline outputs (feature tables, diversity, statistics and
ANCOM-BC2 differential-abundance logs) and writes dashboard-ready tables: one CSV
per table plus a SQLite database (`out/database.db`) with normalized facts and compatibility
views, in `pipeline/out/`. It also draws the figure set in `pipeline/plots/` and a data
dictionary for the whole database. QIIME2 remains the owner of the differential-abundance
model; the R pipeline imports and reshapes those results rather than refitting them.

A second section derives the design answers from those tables and the field sheets -
what the trial can and cannot support (`design_balance`, `plot_history`,
`plot_position`, `libraries`) and how the community splits between place, date, block
and practice (`beta_partition`, `indicator_species`, `da_sensitivity`). The exploratory
spatial review is not part of the default publication. Each analysis publishes its table; the readings live in the tables
themselves, with a `detail` column per row that says what was run and how to read it.

No QIIME2 and no bash needed: `.qza` files are unpacked and their biom (HDF5) payloads
read directly (biomformat cannot parse QIIME2's sparse layout), and the statistics come
from the pipeline's own CSV logs.

## Run

The pipeline is a Snakemake workflow. From the repository root:

```console
snakemake -s pipeline/Snakefile --cores all
```

`--cores all` is required: Snakemake 9 refuses to run without an explicit core count,
and the in-file default is not honoured on the analysis machine's version.

It builds only what is missing or stale. Required QIIME2 artifacts are named rule inputs;
optional logs and workbooks are inputs when present, and optional file/directory presence and
glob membership are also recorded in rule `params`. Adding or removing an optional file therefore invalidates
its dependents even when the new file has an old timestamp. Config and pipeline scripts are
also dependencies. The stages, in order, are documented in {doc}`stages`; the script-by-script
reference is in {doc}`scripts`.

## Settings

Settings live in `pipeline/config.yaml` (dataset dir, study, dataset, amplicons,
metadata file, `analysis_perm: 999`, composition rank) - the
pre-registered defaults; a cheaper pass is explicit there, not by accident. Permutation
rows carry `n_permutations`. Analytic power is not published by default; the dashboard keeps
a placeholder until a validated distribution/simulation is available.

```{literalinclude} ../_gen/source/pipeline_config.yaml
:caption: pipeline/config.yaml (generated snapshot)
:language: yaml
```

The snapshot is read from the committed `docs-input/` directory by default. Set
`KCBBE_PIPELINE` to a current pipeline-layout directory to refresh it.

The `field_meta`, `field_layout`, `seq_meta`, `soil_moisture_ash` and `soil_chemistry`
settings are optional. A missing workbook produces a header-only CSV for its dependent table
and skips the soil analysis; required core tables still fail if they are empty.
The corresponding environment variables still override these paths.

`faprotax_dir` names the external FAPROTAX-mapper checkout. An empty or incomplete checkout
omits the FAPROTAX rule from the default target and removes stale FAPROTAX outputs; a complete
checkout enables it. `FAPROTAX_DIR` remains an environment override.

The QIIME2 run output is read from
`~/Documenten/Dataset/DubbeleDijken/<dataset>/{results,logs}` (the current dataset is
`all`). QIIME2 metadata comes from `all/data/sample-metadata.tsv`; the legacy
`sample_metadata.tsv` is used only for the additional lab QC columns.

`functional_dataset` names the dataset the step 12/12b (PICRUSt2 + functional DA)
outputs are read from when the main dataset has none - see the fallback note in
{doc}`stages`.

## R packages

data.table, Matrix, rhdf5, biomformat, DBI, RSQLite, vegan, permute, indicspecies,
ggplot2, scales, RColorBrewer, ragg, readxl, ape. ANCOM-BC2 is run by the QIIME2
environment, not by an R package loaded into this pipeline.

## Outputs are overwritten on every run

The `tables` stage first deletes CSVs in `out/` that it no longer produces, so a previous design's
tables can never leak into the database. The keep-list is `KEEP` in {doc}`scripts/stage`:
everything the workflow publishes, plus the FAPROTAX tables and the CSV-only PICRUSt2
and functional sidecars written by the standalone rules. When FAPROTAX is disabled, the tables stage removes
its stale CSV and plot outputs instead of leaving them looking current.

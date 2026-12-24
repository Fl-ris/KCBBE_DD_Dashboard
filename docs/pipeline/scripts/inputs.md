# `pipeline/R/inputs.R`

Readers and joins for the QIIME2 artifacts, sample metadata, field/sequencing workbooks and
soil workbooks. Missing optional sheets skip their dependent tables; required core inputs
still fail.

## QIIME2 and sample metadata

Readers for the QIIME2 outputs (`.qza` artifacts: biom HDF5 feature table, taxonomy, PCoA,
distance matrices, rarefaction `.qzv`), the sample metadata and the pipeline's log CSVs.
No QIIME2 or bash needed: a `.qza` is a zip whose payload is text or HDF5 - biomformat
cannot parse QIIME2's sparse layout, so the biom payloads are read directly through `rhdf5`.

Conventions used by the rest of the pipeline: taxon labels come from `taxon_label()`
(`"F (indet.)"` for a genus inside family F), and the design is block > plot > core with
`plot_date_unit` as the independent sampling unit. Taxonomy ranks: SILVA 144 (16S) uses
`d..g`; UNITE ITS dynamic uses `k..sh`.

## Functions

| function | what it reads |
| --- | --- |
| `read_qza_table(qza)` | the biom feature table inside a `.qza` (HDF5 payload via rhdf5) |
| `read_taxonomy(qza)` | the taxonomy artifact |
| `read_pcoa(qza)` | PCoA coordinates from the empress artifact |
| `read_distance_matrix(qza)` | distance matrices (UniFrac, Bray-Curtis, ...) |
| `read_rarefaction(qzv, amplicon)` | step-10 rarefaction curves from the `.qzv` |
| `read_meta(tsv)` | the sample metadata, including the lab QC columns |
| `read_csvs(files, tag, chr)` | the pipeline's log CSVs (steps 03–14), with checked types |
| `clean_rank`, `parse_lineages`, `taxon_label` | taxonomy handling and display labels |
| `to_numeric_checked`, `rename_if`, `and_list`, `or_list` | small helpers for the readers |

## Field and sequencing metadata

The field side of the design: what the trial's own spreadsheets say about every parcel,
every period and every library. The QIIME2 metadata is what the statistics run on; these
three sheets are not in it, and reading them makes three things queryable:

- `plot_history` — which crop and inputs each parcel carried per period, so a farming
  effect can be compared with the legacy of what grew there;
- `plot_position` — where a parcel sits: practice comes in runs of three adjacent parcels,
  so the spatial confound can be tested instead of assumed away;
- `libraries` — wet-lab provenance (indexes, PCR cycles, dilution, pooled input) next to
  the pipeline's read counts, so a technical gradient can be told apart.

The field map's own period columns drive `plot_history` (what happened on each parcel
between 2021 and the sampling dates: crop or bare, amendment, under-sown, and the brackish
flooding window), and `plot_position` carries the map facts the derived analyses need:
block, the parcel's position in the map's order, the practice, and the run of three
adjacent parcels that practice is handed out in (`run_id`, `run_slot`, `run_length`) - the
unit a practice effect is confounded with.

`add_unit_position()` adds the parcel/run columns to `samples`; `fieldmeta_run_info()`
reports which sheet columns were missing - it is called by the `run_info` stage with the
tables still in memory, because a table read from CSV cannot carry that report.

## Functions

| function | what it does |
| --- | --- |
| `FM_FILES`, `fm_get`, `fm_sheet` | locate and read the field spreadsheets |
| `fm_text`, `fm_classify`, `fm_block`, `fm_practice` | text and label handling for the map's Dutch column names |
| `read_plot_history()` | `plot_history`: parcel × period |
| `read_plot_position(samples)` | `plot_position`: parcel × position, runs of three |
| `read_field_layout()` | the field map layout |
| `read_libraries(samples)` | `libraries`: the sequencing-run sheet, with `in_pipeline` |
| `unit_position`, `add_unit_position` | parcel/run columns on `samples` |
| `fieldmeta_run_info(tables)` | the missing-column report for `run_info` |

## Soil metadata

The soil-chemistry side of the design: two lab spreadsheets that sit next to the field
sheets, one row per soil sample, keyed by the same `soil_ID` the sequencing libraries
carry:

- `soil_moisture_ash` — gravimetric moisture and ash content per soil sample (oven
  110 °C for 24 h, ash oven 600 °C for 3 h, two repeats where the sheet holds them),
  averaged over the repeats: moisture = (wet − dry) / wet and ash = residue / wet, both
  on the wet weight as delivered;
- `soil_chemistry` — ICP-MS element concentrations in mg/kg wet weight "as delivered":
  18 elements after the Mg and Pb isotope pairs (m/z 24+26, 206+208) are averaged into
  one column each, with the `icp_run` of the digestion and a `qc_note`.

Readers and joins only, no statistics — the same contract the field sheets keep: a
missing file skips its table with a printed note, so a build without the soil folder
still gets every other table. The dashboard joins both tables to `samples` by
`sample_id` (the sheet's `soil_ID`); a soil sample that was never sequenced has no
`samples` row, and the Correlations tab's soil scatter draws only the libraries that
carry both sides.

Three things the reader has to know, because the workbooks invite the wrong reading:

- **The sheet's own averages are not read.** Its "Average ash content" column is empty
  wherever the two repeat cells exist but the formula was not filled in, so the averages
  here are recomputed from the per-repeat fractions (`moisture_n` / `ash_n` say how many
  repeats went into each).
- **Wet weight, as delivered.** Concentrations are mg/kg wet weight; the workbook's own
  note leaves dry-weight normalisation open, so the pipeline publishes what the lab
  delivered and nothing derived from it (`caution_soil_chemistry_wet_basis` in
  `run_info`). Moisture and ash are on the same wet-weight basis, so the two tables can
  normalise each other if a reader wants to.
- **Absences are published, not dropped.** Rows without a measurement carry a `qc_note`
  with the reason from the workbook's missing-data sheet (explosion, copy-paste error,
  not found in digest), so an absence is visible instead of silent.

## Functions

| function | what it does |
| --- | --- |
| `SOIL_FILES`, `soil_get`, `soil_sheet` | locate and read the two spreadsheets (env-overridable, like the field sheets') |
| `read_soil_moisture_ash` | the repeat blocks of the moisture sheet into one row per soil sample |
| `read_soil_chemistry` | the cleaned ICP sheet into one row per soil sample, isotope pairs averaged |
| `soil_run_info` | the run-record rows: coverage, units, and the wet-weight caution |

## What it does not do

- No dry-weight normalisation, no unit conversion, no outlier removal: the lab's numbers
  as delivered, with the workbook's own flags.
- No statistics on the soil values; the dashboard's Correlations tab draws the Spearman
  scatter, and any model that uses the tables as covariates is the analysis's choice.

# `40_fieldmeta.R`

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

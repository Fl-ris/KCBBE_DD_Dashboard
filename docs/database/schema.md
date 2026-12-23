# Database schema

All structure lives in `DB/database.sql`. The publish stage executes that file, imports the
published CSV facts into normalized tables, creates the compatibility views, and synchronizes
the data dictionary with the resulting SQLite catalogue. The current build has **33 base tables
and 45 views** (78 user objects); SQLite's automatic primary-key indexes are not separate schema
indexes. Change the schema and its consumers together.

```{literalinclude} ../_gen/source/database_schema.sql
:caption: DB/database.sql (generated snapshot)
:language: sql
```

The snapshot is read from the committed `docs-input/` directory by default. Set
`KCBBE_PIPELINE` to a current pipeline-layout directory to refresh it; the source of truth
remains `DB/database.sql` in the pipeline.

## Normalized facts and compatibility views

The base tables hold entities and facts rather than repeated wide dashboard rows: `amplicon`,
`sampling_unit`, `sample`, `library`, `parcel`, `taxon`, `taxon_lineage`, `abundance`,
`ordination_*`, `distance_pair`, `scope_*`, `soil_*`, `da_run`/`da_result`, and the imported
result tables. The dashboard-facing names are views over those facts. In particular,
`samples`, `libraries`, `taxa`, `taxa_abundance`, `scope_metrics`, `beta_*`, `rarefaction`,
`da_qiime`, `da_sensitivity`, `design_balance`, `indicator_species`, and the wide soil tables
retain their published columns for existing dashboard queries.

`da_sensitivity` is a view of the tested genus-level farming rows in `da_qiime`, including
non-estimable rows for audit. Its CSV is the same projection; it is not the retired DESeq2
variant table. `design_balance` is likewise a derived compatibility view/CSV, not another stored
wide fact table.

`library.seq_sheet_available` records whether the sequencing-sheet `libraries` export was
available. Sample-derived library facts remain normalized when that optional export is absent,
so `samples` stays complete; the `libraries` view filters on this flag and therefore agrees with
the header-only `libraries.csv` placeholder.

## Keys and joins

The schema declares primary and foreign keys and the publish stage enforces them with
`PRAGMA foreign_keys = ON` followed by `PRAGMA foreign_key_check`. Examples include:

- `sample(sample_id)`, `sampling_unit(plot_date_unit)`, `parcel(block, veldnr)`, and
  `taxon(taxon_id)`;
- `library(amplicon, sample_id)` and `abundance(amplicon, sample_id, taxon_id, count_unit)`;
- `da_result` references `da_run` and `taxon`; `indicator_result` references `taxon`;
- `soil_measurement(sample_id, analyte)` references `soil_sample` and `soil_analyte`.

A child row pointing at a sample, library, or taxon that was never published aborts the build
rather than landing in the dashboard as a dangling reference. A healthy build has an empty
`PRAGMA foreign_key_check`.

Two identity cases remain intentional rather than being forced into a misleading key:

- libraries outside the dashboard pipeline can have no `samples` row, and soil-only samples can
  have no sequencing library or sampling unit;
- a field sample is shared by amplicons, while a library key is `(amplicon, sample_id)`. The
  normalized `sample`/`library` views preserve that distinction.

The old polymorphic `taxa_abundance.scope_id` key is no longer stored in the base facts:
`abundance` uses library and taxon keys, and the scope views derive aggregate cells through
`scope_entity` and joins.

## Views by use

| view | use it for |
|---|---|
| `v_ta_sample`, `v_ta_all`, `v_ta_date` … `v_ta_farming_crop` | the published abundance scopes, derived from source-level facts. |
| `v_top_taxa` | `taxa_abundance` filtered to `rank_in_scope <= 10`. |
| `samples`, `libraries` | library-level metadata, read flow, alpha metrics, and sequencing-run annotations. |
| `v_samples_units` | plot × date units with their core count. |
| `v_farming_alpha`, `v_library_alpha` | alpha summaries and library-level alpha values. |
| `beta_ordination`, `beta_axes`, `beta_pairwise`, `beta_within` | imported PCoA, pairwise distances, and within-scope summaries. |
| `rarefaction` | alpha-rarefaction curves. |
| `da_qiime`, `v_da_significant`, `v_da_qiime_label` | imported ANCOM-BC2 results and primary/significant subsets. |
| `da_sensitivity` | QIIME2 pseudo-count sensitivity rows for the farming/genus contrast. |
| `design_balance`, `v_design_balance_long`, `v_design_balance_source` | design counts in wide and long forms. |
| `indicator_species`, `soil_correlations`, `soil_chemistry`, `soil_moisture_ash` | the remaining dashboard compatibility tables. |
| `v_reads_flow` | raw → denoised → filtered reads per library with depth and alpha metrics. |

## How the database is built

The `publish` stage ({doc}`../pipeline/scripts/stage`) writes to a `database.db.building` temp
file: execute the schema with `PRAGMA foreign_keys = ON`, append normalized facts with
`dbAppendTable` (which checks column names), create the views, check `PRAGMA foreign_key_check`,
synchronize `data_dictionary.csv` with the actual tables and views, run `VACUUM`, then rename
atomically over the real `out/database.db`.

# Database schema

All structure — the 32 tables, 11 declared indexes and 14 views — lives in one file,
`DB/database.sql`. The publish stage executes it before appending rows, and a table whose
columns stop matching that file fails the run rather than drifting from it. Change the schema
and its consumers together.

```{literalinclude} ../_gen/source/database_schema.sql
:caption: DB/database.sql (generated snapshot)
:language: sql
```

The snapshot comes from the sibling `KCBBE_Datadashboard` checkout when available. CI uses
a placeholder because that private pipeline checkout is not part of this repository; the
source of truth remains `DB/database.sql` in the pipeline.

## Keys

The schema carries real keys, enforced at build time (`stage.R` sets
`PRAGMA foreign_keys = ON`):

- **Primary keys** on the dimension tables: `samples` (`amplicon`, `sample_id`),
  `taxa` (`amplicon`, `rank`, `taxon`), `taxa_abundance` (`amplicon`, `rank`, `scope`,
  `scope_id`, `taxon`), and `plot_history` (`block`, `veldnr`, `period_key`).
- **Foreign keys** on child tables that point at them: `rarefaction`, `qc_samples`,
  `beta_ordination`, `beta_pairwise` (both sides), and `picrust2_abundance` → `samples`;
  `da_qiime`, `da_sensitivity`, and `indicator_species` → `taxa`, including amplicon and rank.

A child row pointing at a sample or taxon that was never published aborts the build rather than
landing in the dashboard as a dangling reference. A final `PRAGMA foreign_key_check` is belt and
braces and is empty on a healthy build.

Two joins are deliberately **not** declared:

- `libraries.sample_id` — libraries with `in_pipeline = 0` have no sample, by design;
- `taxa_abundance.scope_id` — polymorphic: a sample_id, date, year or an `"a | b"` combination
  depending on `scope`; only `scope = 'sample'` rows point at `samples`, which is what the
  `v_ta_*` views join on.

A dashboard can join on the declared keys without checking.

## Indexes

The declared indexes are `ta_key`, `ta_taxon`, `taxa_key`, `samp_key`, `samp_farm`, `daq_key`,
`das_key`, `power_key`, `beta_key`, `rare_key`, and `pic_key`.

## Views

The 14 views are listed here by use; definitions are in the schema file above.

| view | use it for |
|---|---|
| `v_ta_date` … `v_ta_farming_crop` | the eight derived `taxa_abundance` scopes, re-aggregated from sample rows on query. |
| `v_top_taxa` | `taxa_abundance` filtered to `rank_in_scope <= 10`. |
| `v_samples_units` | plot × date units with their core count. |
| `v_farming_alpha` | alpha per farming practice with mean, SE and 95% interval. |
| `v_da_significant` | imported ANCOM-BC2 rows with `significant = 1` and `is_tested_variable = 1`. |
| `v_da_qiime_label` | primary display-label rows within each tested/covariate term group (`is_label_primary = 1`); filter on `is_tested_variable` for treatment effects. |
| `v_reads_flow` | raw → denoised → filtered reads per library with depth and alpha metrics. |

## How the database is built

The `publish` stage ({doc}`../pipeline/scripts/stage`) writes to a `database.db.building` temp
file: execute the schema with `PRAGMA foreign_keys = ON`, append every table with `dbAppendTable`
(which checks column names), restrict `taxa_abundance` to the two source-level scopes (`sample`,
`all`), check `PRAGMA foreign_key_check`, run `VACUUM`, then rename atomically over the real
`out/database.db`.

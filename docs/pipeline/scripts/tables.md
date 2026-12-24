# `pipeline/R/tables.R`

Builds every dashboard table from the QIIME2 outputs; `run_tables()` returns the named
list that {doc}`run` writes to CSV + SQLite.

Conventions:

- Counts come from `table-filtered.qza` (step 08, un-rarefied) while alpha metrics come
  from step 10 (rarefied), so per-sample totals differ by design.
- `taxa_abundance` and `scope_metrics` are keyed by `(amplicon, rank, scope, scope_id)`.
- Diversity and field analyses retain the `"sample"` (library) and `"unit"` (plot × date)
  grains where appropriate. The ANCOM-BC2 contrast is imported with the replicate unit used by
  the upstream QIIME2 step; this stage does not choose a new counting unit.
- The primary distance per amplicon: `weighted_unifrac` (16S), `bray_curtis` (ITS)
  (`PRIMARY_DISTANCE`). Only term-level ANCOM-BC2 CSVs are imported; summary and structural-zero
  audit exports are not model rows.

## Functions

| function | builds |
| --- | --- |
| `build_run_info(cfg, meta, t_start)` | the provenance and caveat rows of `run_info` |
| `amp_inputs`, `read_flow` | per-amplicon input resolution and the read flow (raw → trimmed → ITSxpress → denoised → filtered) |
| `build_samples(inp)` | `samples`: metadata, lab QC, read flow, depth, alpha, PCoA axes, top genus |
| `build_sample_taxa_summary(inp, rank)` | the top genus per library |
| `build_taxa(inp)` | `taxa`: the taxonomy dimension, one row per display label |
| `add_scope_id`, `scope_long` | the scope machinery shared by the abundance tables |
| `build_taxa_abundance(inp, scopes, ranks)` | `taxa_abundance`: reads and pct per scope × rank × taxon |
| `build_scope_metrics(inp, scopes)` | `scope_metrics`: alpha metrics per scope cell |
| `build_beta(inp, scopes)` | `beta_ordination`, `beta_axes`, `beta_pairwise`, `beta_within` |
| `build_da_qiime(cfg)` | `da_qiime`: imported QIIME2 ANCOM-BC2 statistics, sensitivity verdicts and robust-significance flags |
| `build_step_summaries(cfg)` | `step_summaries`: every step 03–14 summary log stacked |
| `build_qc_samples(cfg)` | `qc_samples`: step 13's per-library QC verdicts |
| `build_results_summary(cfg)` | `results_summary`: step 14's verdict per analysis and test |
| `picrust_dirs`, `build_picrust2`, `build_da_functional` | the step 12/12b tables, from the main dataset or `functional_dataset` |
| `build_picrust2_summary`, `build_picrust2_nsti` | the step-12 quality summaries, with `source_dataset` |
| `build_rarefaction(inps, meta)` | `rarefaction`: step-10 rarefaction curves, metadata denormalised |
| `build_tests(cfg)` | `alpha_tests`, `beta_tests`: step 10's test results |

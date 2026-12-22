# Published outputs

The pipeline writes `out/<table>.csv` files and publishes the database tables from
`DB/database.sql` into `out/database.db`. Counts depend on the QIIME2 dataset and on optional
field, soil and PICRUSt2 inputs, so this page describes the grains rather than freezing row counts.
The database side — keys, indexes, views and the schema file — is documented in
{doc}`../database/schema`.

| table | grain | contents |
|---|---|---|
| `samples` | library x amplicon | metadata (date, year, sample type, farming, crop, block, plot, core, `plot_date_unit`, field name), lab QC, read-flow counts, rarefaction depth, alpha metrics, primary-distance PCoA axes and top genus per library. `rarefied_at = NA` marks a library excluded by step 10. |
| `taxa` | amplicon x rank x taxon | taxonomy dimension with representative lineage, classification depth and label-level size/prevalence summaries. |
| `taxa_abundance` | amplicon x rank x scope x scope_id x taxon | reads and percentages for each scope, with `rank_in_scope` for top-N filters. The database holds the source-level scopes; derived scopes are exposed through `v_ta_*` views. |
| `scope_metrics` | amplicon x scope x scope_id x metric | alpha-metric summaries (n, mean, sd, SE, interval, extrema) for dashboard figures. |
| `alpha_tests`, `beta_tests` | analysis x variable x metric / distance | step-10 Kruskal–Wallis and PERMANOVA/PERMDISP results, including stratified-permutation details and the samplewise repeat. |
| `beta_ordination`, `beta_axes` | library x amplicon x distance / axis | PCoA coordinates and variance explained. |
| `beta_pairwise` | library pair x amplicon x distance | unordered pairs with distances, both sides' metadata and relation flags. |
| `beta_within` | amplicon x distance x scope cell | within-group mean and median distances used by PERMDISP. |
| `rarefaction` | library x metric x depth x `iter` | step-10 alpha rarefaction curves and library metadata. |
| `da_qiime` | method x amplicon x variable x rank x lineage x contrast | imported QIIME2 ANCOM-BC2 results: natural-log LFC, SE, W, raw p, BH q, estimability, sensitivity and robust-significance flags. Genus-level farming rows are the dashboard's taxonomic contrast; family runs remain exploratory. |
| `da_functional` | ko_set x amplicon x KO x term | ANCOM-BC2 over predicted functional abundances, including the nitrogen/farming analysis. |
| `da_sensitivity` | amplicon x genus x contrast | the genus-level farming rows with QIIME2's imported pseudo-count sensitivity verdicts. Non-estimable rows are retained for audit; the dashboard card uses estimable primary rows. This is not a collection of alternative R models or counting units. |
| `power_mde` | amplicon x method x contrast x kind x effect size | analytic power calculated from ANCOM-BC2 SEs for the regenerative-versus-conventional contrast. Summary rows give the configured-target (default 80%) minimum detectable effect at median/quartile SEs; curve rows give power at multiples of that effect. No model is refitted and no simulation is claimed. |
| `step_summaries` | step x amplicon | stacked QIIME2 step logs and summaries. |
| `qc_samples` | library x amplicon | step-13 QC verdicts, retention, NSTI and replicate-concordance flags. |
| `results_summary` | analysis x amplicon x test | step-14 test coverage, significant counts and smallest p/q values. |
| `picrust2_abundance` | library x amplicon x marker | step-12 predicted KO/EC/pathway abundances. |
| `picrust2_summary` | amplicon | CSV-only step-12 placement/NSTI/read summary with its source dataset. |
| `picrust2_nsti` | sample x amplicon | CSV-only per-sample NSTI summary. |
| `run_info` | setting | provenance, permutation/analytic-power settings and design caveats. |
| `data_dictionary` | table x column | generated descriptions of the published tables and columns. |
| `plot_manifest` | figure | figure folder, title, caption, source tables and render status. |
| `plot_history` | parcel x period | field-map history between sampling periods. |
| `plot_position` | parcel | block, map position, practice and the run of adjacent parcels receiving that practice. |
| `libraries` | library x amplicon | sequencing-run metadata and whether the library belongs to this analysis. |
| `soil_moisture_ash` | soil sample | moisture and ash measurements, averaged over repeats where available. |
| `soil_chemistry` | soil sample | ICP-MS element concentrations and run/QC annotations. |
| `design_balance` | amplicon x scope x factor x level x block | observations, independent units, libraries, plots and cores for each design level. |
| `beta_partition` | amplicon x unit x model x term | RDA variance partitioning with raw/adjusted R2 and permutation details. |
| `spatial_structure` | amplicon x test x variable | spatial structure and label-swap nulls that retain the field's run structure. |
| `indicator_species` | amplicon x rank x genus x practice | IndVal.g indicators with within-date and within-block permutation schemes; this remains a separate question from ANCOM-BC2. |
| `soil_correlations` | amplicon x metric x soil variable x stratum | pooled and adjusted soil–diversity correlations with q-values and caveats. |

The FAPROTAX tables (`faprotax_groups`, `faprotax_coverage`) are optional standalone outputs when
the configured external mapper checkout is available.

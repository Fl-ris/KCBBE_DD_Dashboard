# Reading the analyses

How to read the sampling design, the derived analyses, and the differential-abundance
results. Tables are catalogued in {doc}`outputs`; caveats for display are in {doc}`caveats`.

## The sampling design, so the tables are read correctly

The trial takes **two cores per plot per date** (`core` 1 and 2). Those cores are technical
repeats, not independent field replicates: the independent 2025 unit is **plot x date**
(`plot_date_unit`), with 22 units (12 regenerative and 10 conventional). The 2024 baseline
has no farming/crop treatment label and stays out of treatment contrasts. Plot labels can
also pool parcels, so a label is not necessarily one parcel.

The field map (`plot_position`) records three blocks of twelve parcels and practice runs of
three touching parcels. Only part of the map was sequenced: B3 was never sequenced, and all
conventional units are in B1. Block and practice are therefore confounded, and crop and date
are also confounded. These are design limitations, not something a model can remove by adding
a covariate.

`run_info` and `design_balance` carry the design counts and cautions. The ANCOM-BC2 logs carry
the actual samples, fixed effects and replicate unit used for each imported contrast.

## What the design can and cannot answer

The derived tables answer separate questions; none of them is a substitute for the QIIME2
contrast:

- **`design_balance`** shows how many observations, independent units, libraries, plots and
  cores support each design level. Empty cells are retained so missing blocks or practices are
  visible.
- **`power_mde`** is an analytic power calculation from the imported ANCOM-BC2 natural-log LFC
  standard errors. Summary rows report the configured-target (default 80%) minimum detectable
  effect at the median and quartile SEs; curve rows report power at multiples of that effect. The
  `contrast` and `power_target` fields record the imported comparison and configured target. The calculation uses a
  conservative raw-p threshold of `0.05 / n_taxa_tested`; it does not rerun ANCOM-BC2, simulate
  communities, or claim that a simulated model reproduced the upstream fit.
- **`beta_partition`** partitions community variation with RDA and permutation tests. It is a
  separate community-level analysis, not a differential-abundance test.
- **`spatial_structure`** examines spatial structure and label-swap nulls that retain the field's
  practice-run structure. It is available only when the field map is present.
- **`indicator_species`** reports IndVal.g indicators for genera faithful to a practice, with
  within-date and within-block permutations. An indicator asks for abundance *and* faithfulness;
  it is not another fold-change estimate.
- **`da_sensitivity`** reshapes the imported ANCOM-BC2 pseudo-count sensitivity results. It does
  not refit the contrast under alternative counting units or filters. Non-estimable rows remain
  available for audit, but the dashboard sensitivity card uses estimable primary rows only.
- **`soil_correlations`** is a pooled and adjusted soil–diversity correlation screen, with
  multiple-testing q-values and coverage caveats.

## Differential abundance: QIIME2 ANCOM-BC2 is canonical

**`da_qiime`** contains the results imported from the QIIME2 step 11 ANCOM-BC2 artifacts and
logs. The upstream step collapses the filtered feature tables to genus, applies each analysis'
subset/fixed-variable rules and the step-10 rarefaction exclusions, derives replicate units, and
fits the model (including a random plot intercept where needed). The R dashboard pipeline does
not choose between rarefied and unrarefied count inputs or recalculate that model.

The important columns are:

- `variable` is the model term, not just the file name. `is_tested_variable` identifies the
  term that the analysis was designed to test; covariate terms must not be presented as the
  farming effect.
- `lfc` is the bias-corrected **natural-log** fold change. `exp(lfc)` is the fold change; it is
  not a log2 estimate and no shrinkage is applied by this pipeline.
- `se`, `W`, `pvalue` and `qvalue` are the imported ANCOM-BC2 statistics. The QIIME2 run uses
  the BH adjustment requested by the dataset script.
- `estimable` records whether the lineage could be estimated. `significant_q` is the plain
  `q < 0.05` flag. `passed_sensitivity` is the pseudo-count sensitivity verdict, and
  `significant` is QIIME2's robust `diff_robust` result (the q threshold together with that
  sensitivity check).
- Several lineages can share a display label. `n_lineages_per_label` records that within each
  tested/covariate term group, and `is_label_primary` marks the primary row in that group;
  `v_da_qiime_label` exposes those primary rows. Filter on `is_tested_variable` for the treatment
  view so a covariate cannot displace the farming effect.

The exploratory `rank = family` rows are retained but are not silently substituted for the
genus-level contrast. `da_sensitivity` publishes the farming/genus rows with their sensitivity
flags for the dashboard's robustness card; its estimability flag prevents non-estimable rows from
being counted as failed sensitivity tests.

The dashboard's volcano, effect bars and table all read this same published contrast. Its power
card reads `power_mde`, and its sensitivity card reads `da_sensitivity`; no alternative method
comparison is published.

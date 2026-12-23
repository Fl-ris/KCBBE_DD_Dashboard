# Known caveats

Caveats to show next to the numbers. The machine-readable versions live in `run_info`
(the `caution_*` settings and permutation counts) —
the [generated provenance page](../_gen/provenance.md) renders them all;
this page collects the ones that need a sentence of context.

- Step 10's alpha and beta p-values are computed **per library**, so they are too small
  (docs/STATISTICS.md section 12). The ANCOM-BC2 contrast is separate: its upstream QIIME2
  step derives replicate units and uses a plot random intercept where needed.
- Step 09's FastTree alignment is not reproducible across reruns of step 08, so 09/10
  (Faith PD, weighted UniFrac) can shift slightly; step 08 also reshuffles features,
  which moves the seeded rarefaction draw (README 09 "Known limitation").
- QIIME2 artifacts are required inputs to the tables stage. If an expected ANCOM-BC2
  artifact or log is missing, the run stops rather than silently substituting another model.
- **The sequenced part of the field is not the field.** 15 of 36 parcels, 5 of 12
  practice runs; block B3 has no library; every conventional unit sits in B1. Any
  statement about practice is a statement about B1's ground as much as about practice,
  and a statement about block B3 is not supported by this data at all (`plot_position`,
  `design_balance`).
- **Only three sampling dates are in the dashboard.** The soil workbooks list five
  (2024-08-05, 2025-04-09, 2025-08-20, 2026-03-17, 2026-09-09); the pipeline has
  processed the first three, so date effects here are contrasts among those, not a time
  series.
- **18S outputs depend on the selected dataset and targets.** The current `all` dataset
  includes the configured 18S targets; functional PICRUSt2/FAPROTAX outputs remain optional
  and are mainly available for the 16S functional dataset.
- **No negative controls, no amendment dates, no salinity measure.** No amendment or
  fertilisation dates, no salinity measure (the brackish inundation is a window on the
  map, not a number), and no extraction blanks or PCR negatives in what this copy holds -
  so the indicator results and any low-biomass claim carry that caveat with them.
- **The soil tables are the lab's numbers, not a calibrated covariate.**
  `soil_moisture_ash` covers the 2025 dates only (26 of 48 sequenced libraries; the
  2024-08-05 samples were not measured), and `soil_chemistry` is mg/kg wet weight as
  delivered - not dry-weight normalised, so a wetter sample reads lower for the same dry
  mass (`caution_soil_chemistry_wet_basis` in `run_info`). Sodium was updated by hand in
  the workbook, and the rows without a measurement are published with a `qc_note` rather
  than dropped.
- **The soil screen is underpowered by design, and some pairs were never measured.**
  `soil_correlations` screens every diversity metric against every soil variable, but only
  the measured ones enter it: Bi, In, Sc and Y are empty columns in the ICP workbook and ITS
  carries no Faith's PD, so those pairs are published with a caveat rather than a test. With
  26-43 libraries and 80 tests per family the detectable effect is around |rho| 0.45; libraries
  are technical repeats, so a confirmatory analysis should use plot × date units. So a
  null at q < 0.05 is the expected shape of the answer, not a failure - read the closest
  misses the dashboard lists as hints.
- **Purity QC cannot be used as an exclusion rule here.** 98 of 192 libraries carry a
  corrected PCR-product A260/A280 and A260/A230 pair that lies in a plausible ratio range
  (`pcr1_ratios_sane`); readings above 30 were divided by a thousand as a likely
  units-of-measure slip, and the rest stay visible as they are. `libraries` publishes
  both the numbers and the flag; nothing filters on it.
- **Index batch and analysed status are confounded in the current data**: the XT index
  sets run alongside analysed/unanalysed status (`xt_index_set`), so `libraries` must
  not be read as though index set were an independent technical covariate.

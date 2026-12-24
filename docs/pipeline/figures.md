# Figures

The static figure set is listed in `plot_manifest`, with five sections in `R/figure_sections.R`.
The published directories remain `00_overview` (read flow, design, field map, depths and QC), `10_alpha` (diversity and
rarefaction), `20_beta` (ordination and distance tests), `30_taxonomy` (composition and
prevalence), and `40_da` (the imported ANCOM-BC2 volcano plus the separate indicator analysis).
The dashboard additionally renders effect-bar and pseudo-count-sensitivity cards from
`da_qiime` and `da_sensitivity`; its analytic-power card is a placeholder.

The differential-abundance figures read those published tables. They do not refit a model, shrink
effects, or compare counting units. If a published table has no rows
for a figure, the figure stage records that explicitly rather than silently drawing a different
contrast.

The generated figure gallery of this site (Phase 3, from `plot_manifest.csv`) shows every
figure with its caption beside it.

## Colours are fixed, not chosen per figure

Farming practices have one colour pair across every figure: **blue `#0072B2` is conventional,
green `#009E73` is regenerative, grey `#b0b7bd` is a library with no farming practice** (the
2024 baseline survey). They are set by `farm_fill()`, `farm_colour()` and `farm_shape()` in
{doc}`scripts/figures`, not by a palette call inside each figure. Where a figure already
spends colour on something else — the PCoA panels, which colour by crop, block or sample type —
the practice moves to point **shape**. Vermillion `#d55e00` against grey is reserved for
**flags**, such as an excluded library or a robust ANCOM-BC2 significance flag; it is never a
practice. Continuous scales belong to their own legend and say nothing about farming.

## Where the words live

A PNG carries the axes, a title and one short `fig_note` line; the caption lives in
`plot_manifest` and the database, so a figure that gets resized, embedded or printed somewhere
else cannot lose its context. `plot_manifest.caption` is the column a dashboard should render
beside the image.

A figure function that dies part-way is published, not printed only to a console:
`make_plots()` records it in `plot_manifest` as a `FUNCTION_<name>` row with the error and
announces it on the console, so a section cannot die on its first line and the summary still
read "0 failed".

The indicator panels remain a separate analysis. Their caps are per practice inside a panel,
and their subtitles state what each practice reached in total rather than hiding a practice
because another practice supplied more bars.

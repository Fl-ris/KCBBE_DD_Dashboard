# `pipeline/R/figure_sections.R`

The five figure-section functions live here. Their published directory names are retained for compatibility; the code files no longer have numeric prefixes.

## Overview

Figures in `plots/00_overview/` (9): how the data were produced - the methods flow, read
flow, the parcel layout and which of it was sequenced, what each block can support,
sequencing depth per sample, yield per step, and the laboratory QC.

One function, `vis_overview(tb)`, draws the section from the published tables; every figure
it writes goes through `v_save()` in {doc}`figures`, so each has its `plot_manifest`
row (title, caption, source tables, draw warnings, whether it wrote).

## Alpha diversity

Figures in `plots/10_alpha/` (19): within-library diversity per group - alpha by practice, date,
crop and block - the rarefaction curves, and the step-10 Kruskal-Wallis test results.

`v_p_alpha(tests, amp, sc, met)` formats the test sentence that goes beside the figures:
Kruskal-Wallis H, p, and the sample and group counts - with the caveat that the p is **per
library, not per plot** carried in the string itself, so a figure cannot be read without
the pseudoreplication note (see {doc}`../caveats`).

`vis_alpha(tb)` draws the section.

## Beta diversity

Figures in `plots/20_beta/` (23): PCoA ordinations per distance and unit, barplot
distances, within/between distances, and the practice-label null.

`v_p_beta(tests, amp, sc, dst)` formats the PERMANOVA/PERMDISP sentence - pseudo-F and p
for both tests, with the note that PERMDISP p < 0.05 means the groups differ in spread,
which PERMANOVA also reads as a difference.

`vis_beta(tb)` draws the section. The ordinations use the pipeline's own PCoA axes
(`beta_ordination` under the primary distance of the amplicon), so the figures and the
tables show the same axes rather than a fresh decomposition.

## Taxonomy

Figures in `plots/30_taxonomy/` (20): composition per sample and per group at every rank -
phylum and family stacked areas, top-genus bars, genus heat maps, the top-20 panel, and the
practice contrasts.

`top_other(d, n, by, pick_by)` is the lumping helper: keep the `n` most abundant taxa
(`TOPN = 12`) and fold the rest into `"other"`. `pick_by` chooses *which* taxa keep their
name; composition figures pick over the whole figure (`pick_by = character(0)`) so one
colour is one taxon in every bar, and the lumped rows are collapsed per bar. The grouping
key joins the columns and the taxon with a separator, because `paste()` ignores `sep` for a
single grouping column and would then match nothing.

`top_cover(d)` reports what the kept taxa cover; `vis_taxonomy(tb)` draws the section.

## Differential abundance and indicators

`vis_da(tb)` draws the static differential-abundance and indicator figures in `plots/40_da/`.
It reads the imported `da_qiime` ANCOM-BC2 rows and the separate `indicator_species` table; it
does not refit a model or recalculate a contrast.

For each amplicon, the volcano uses the genus-level farming term, the primary display label and
the regenerative-versus-conventional contrast. The x-axis is the imported natural-log LFC and
the y-axis is `-log10(qvalue)`. Colour and the effect-bar figure use QIIME2's robust significance
flag (`q < 0.05` together with `passed_sensitivity`). Effect bars use the imported LFC and its
reported standard error; no shrinkage is applied.

The indicator panels remain a complementary analysis: IndVal.g measures abundance and
faithfulness to a practice, with within-date and within-block permutations. They are not another
fold-change method.

The dashboard additionally reads `da_sensitivity` for the imported pseudo-count verdicts.
Its analytic-power card is a placeholder and is not a static recalculation in this script.

## Composition

The composition mode draws one small pie of the composition per library plus one pooled, at any taxonomic
rank. Reads the published tables (`out/taxa_abundance.csv` and `out/samples.csv`) with the same R
packages as the other figure sections.

```console
Rscript pipeline/run.R composition                        # kingdom, all configured amplicons
RANK=phylum Rscript pipeline/run.R composition            # ITS is one kingdom: go deeper to see anything
RANK=genus TOP=10 AMPLICONS=16S Rscript pipeline/run.R composition
```

Writes `plots/composition/composition_<amplicon>.png` and `composition.csv` - the long
table a dashboard can draw its own chart from. Nothing goes into `out/`: that directory
holds the published tables, and this is a picture.

The Snakefile rule passes `RANK` from `config.yaml` (`composition_rank`, currently
`kingdom`) and lists `plot_manifest.csv` as an input, so the pies are redrawn after the
figure rule has cleared stale PNGs across `plots/`.

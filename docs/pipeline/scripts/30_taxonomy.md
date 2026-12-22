# `30_taxonomy.R`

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

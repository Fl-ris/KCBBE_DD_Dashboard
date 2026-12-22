# `00_overview.R`

Figures in `plots/00_overview/` (9): how the data were produced - the methods flow, read
flow, the parcel layout and which of it was sequenced, what each block can support,
sequencing depth per sample, yield per step, and the laboratory QC.

One function, `vis_overview(tb)`, draws the section from the published tables; every figure
it writes goes through `v_save()` in {doc}`plots_theme`, so each has its `plot_manifest`
row (title, caption, source tables, draw warnings, whether it wrote).

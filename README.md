# KCBBE_DD_Dashboard

Shiny dashboard for the KCBBE Dubbele Dijken soil data: how the libraries were made and graded, how
diverse and how composed they are, and which genera differ between the two farming practices.

```r
remotes::install_github("Fl-ris/KCBBE_DD_Dashboard")
kcbbedashboard::run_dashboard()
```

## Where the numbers come from

Everything here is read from the published output of the analysis pipeline in
[KCBBE_Datadashboard](https://github.com/Fl-ris/KCBBE_Datadashboard): `pipeline/out/database.db`
(plus `pipeline/plots/composition/composition.csv` and `pipeline/empress/out/` for the Sankey flows
and the phylogenetic figures). The dashboard never recomputes a model; a rerun of
`Rscript pipeline/run.R` in that checkout is all this app ever needs.

The figures are the dashboard's own copies of the pipeline's figure scripts - it rebuilds them from
the same published tables so a reader can pick an amplicon, a rank, a farming arm or a sampling date
instead of opening one PNG per combination. The pipeline keeps its static PNG set for the manuscript
and its figure audit, and `Rscript dev/plot_smoke.R` here draws every figure of this app once (both
amplicons, empty states included) to check the two have not drifted apart.

| tab | drawn by | pipeline step |
| --- | --- | --- |
| QC | `flow_plot()`, `depth_plot()`, `yield_plot()`, `failed_plot()`, `nanodrop_plot()`, `step_log()`, `qc_flags()` | `pipeline/00_overview.R` |
| Statistics / Phyloseq | `tree_plot()`, `bar_plot()`, `ord_plot()`, `heat_plot()`, `alpha_plot()` | `pipeline/10_alpha.R`, `20_beta.R`, `empress/` |
| Statistics / Alpha diversity | `alpha_box_plot()`, `alpha_ci_plot()`, `alpha_heat_plot()`, `alpha_rare_plot()`, `alpha_scatter_plot()`, `alpha_cross_plot()` | `pipeline/10_alpha.R` |
| Statistics / Species overview | `sankey_plot()`, `pie_plot()` | `pipeline/composition.R`, `empress/sankey.py` |
| Statistics / Taxonomy | `tx_stack_plot()`, `tx_heat_plot()`, `tx_prev_plot()`, `tx_richness_plot()`, `tx_species_plot()`, `tx_resolution_plot()` | `pipeline/30_taxonomy.R` |
| Statistics / Differential abundance | `da_volcano_plot()`, `da_ma_plot()`, `da_bar_plot()`, `da_armmeans_plot()`, `da_unit_vs_sample_plot()`, `da_indicator_plot()` | `pipeline/40_da.R` |
| Correlations | `cor_heat()`, `cor_part_plot()` | `pipeline/20_beta.R`, `pipeline/50_analysis.R` |
| Functional analysis | `fa_stack_plot()`, `fa_sample_plot()`, `fa_group_box_plot()`, `fa_coverage_plot()`, `fa_cov_table()` | `pipeline/faprotax.R` |

## Finding the data

The pipeline checkout is found by name next to this one, or set it explicitly:

```r
Sys.setenv(KCBBE_DIR = "~/Documenten/Git/KCBBE_Datadashboard")
```

Without either, the app stops with a message naming the table it looked for rather than showing an
empty tab.

The Functional analysis tab reads two CSVs (`pipeline/out/faprotax_groups.csv` and
`faprotax_coverage.csv`) that `pipeline/faprotax.R` writes when run; it is not part of
`pipeline/run.R`. Run `Rscript pipeline/faprotax.R` once in the pipeline checkout - until then the
tab says so instead of drawing figures. FAPROTAX 1.2.12 is used unmodified (Louca & Parfrey).

## Reading a figure

Every figure sits in its own card with the controls that belong to it in a rail directly to its
left, so no figure is read with its sliders scrolled off another part of the tab. The rails are
sticky: a tall card scrolls past its own controls instead of leaving them behind. The QC tab is the
deliberate exception - there one filtered selection of libraries drives every number, figure and
flag on the tab, so a single rail belongs to the whole tab and no card can disagree with another
about what is in view.

The card buttons are bslib's own: *Expand* (top right, shown on hover) redraws the figure over the
whole window and *Close* or Esc puts it back, which is how the dense figures - the phylogenetic tree,
the composition stacks, the heatmaps - get room without the page becoming one long strip of small
plots. A figure keeps its own height as a minimum, so expanding never shrinks it: a window too
short for a tall figure scrolls it instead.

## Two things to know before reading the statistics

* The differential-abundance tab offers two counting units. The model is the same on both; the
  independent one is plot x date units, and the library-level run reaches significance more often
  because the two cores of one plot are then counted twice. The unit-level column is the headline.
* Where this run found nothing, the cards say so in words instead of drawing an empty figure: 16S
  has no genus at adjusted p < 0.05 in either counting unit, so its effect-size card carries a
  sentence rather than a plot.

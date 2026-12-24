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
`snakemake -s pipeline/Snakefile` in that checkout is all this app ever needs.

The figures are the dashboard's own copies of the pipeline's figure scripts - it rebuilds them from
the same published tables so a reader can pick an amplicon, a rank, a farming practice or a sampling date
instead of opening one PNG per combination. The pipeline keeps its static PNG set for the manuscript
and its figure audit.

| tab | drawn by | pipeline step |
| --- | --- | --- |
| Top organisms | `top_organisms_plot()`, `top_organisms()` | `pipeline/R/figure_sections.R` — the `taxa_abundance` rows summed over the selection |
| QC | `flow_plot()`, `depth_plot()`, `yield_plot()`, `failed_plot()`, `nanodrop_plot()`, `step_log()`, `qc_flags()`, `qc_metrics()` | `pipeline/R/figure_sections.R` — the step logs and the QC tables |
| Statistics / Phyloseq | `tree_plot()`, `bar_plot()`, `ord_plot()`, `heat_plot()`, `alpha_plot()` | `pipeline/R/figure_sections.R`, `empress/` |
| Statistics / Alpha diversity | `alpha_box_plot()`, `alpha_ci_plot()`, `alpha_heat_plot()`, `alpha_rare_plot()`, `alpha_scatter_plot()`, `alpha_cross_plot()`, `alpha_tests_table()` | `pipeline/R/figure_sections.R` |
| Statistics / Species overview | `sankey_plot()`, `pie_plot()` | `pipeline/run.R composition`, `empress/sankey.py` |
| Statistics / Taxonomy | `tx_stack_plot()`, `tx_heat_plot()`, `tx_prev_plot()`, `tx_richness_plot()`, `tx_species_plot()`, `tx_resolution_plot()` | `pipeline/R/figure_sections.R` |
| Statistics / Differential abundance | `da_volcano_plot()`, `da_power_plot()`, `da_bar_plot()`, `da_sensitivity_plot()`, `da_indicator_plot()`, `da_table()` | `pipeline/R/figure_sections.R`, `pipeline/R/analyses.R` |
| Correlations | `cor_heat()`, `cor_part_plot()`, `soil_scatter_plot()`, `soil_corr_heat()` | `pipeline/R/figure_sections.R`, `pipeline/R/analyses.R` (the `soil_correlations` screen), `pipeline/R/inputs.R` (the soil tables) |
| Functional analysis / FAPROTAX annotation | `fa_stack_plot()`, `fa_sample_plot()`, `fa_group_box_plot()`, `fa_coverage_plot()`, `fa_cov_table()` | `pipeline/faprotax.R` (the two FAPROTAX CSVs) |
| Functional analysis / PICRUSt2 predictions | `pic_stack_plot()`, `pic_practice_plot()`, `pic_nsti_plot()`, `pic_sum_table()`, `pic_da_table()` | dataset pipeline steps 12/12b (the full run's 16S libraries) |
| Browse database | `db_catalogue()`, `db_about()`, `db_dictionary()`, `db_fetch()` | the database itself, read-only |

## Looking things up on the web

Every taxon row (Top organisms, the "In these samples" search, the Taxonomy table) and every
PICRUSt2 KO row carries an info button, and the FAPROTAX card has a group picker; all of them
open one dossier modal (`inst/lookup.R`): the label resolved to a clean name (the `(indet.)`
and `genus_epithet` decorations are stripped), the lineage from the published `taxa` table
(works offline), links to NCBI Taxonomy / GBIF / Wikipedia, the NCBI or KEGG entry when the web
answers, a picture from Wikipedia or Wikimedia Commons, and the five most relevant OpenAlex
works. Every fetch is cached on disk for 30 days under the user cache dir and degrades to a
muted line when the network is down; lookups happen on the click only, never on render.

## Finding the data

The pipeline checkout is found by name next to this one, or set it explicitly:

```r
Sys.setenv(KCBBE_DIR = "~/Documenten/Git/KCBBE_Datadashboard")
```

Without either, the app stops with a message naming the table it looked for rather than showing an
empty tab.

The Functional analysis tab reads two CSVs (`pipeline/out/faprotax_groups.csv` and
`faprotax_coverage.csv`) that `pipeline/faprotax.R` writes; its rule is part of the default
build, so `snakemake -s pipeline/Snakefile` in the pipeline checkout writes them. Until they
exist the tab says so instead of drawing figures. FAPROTAX 1.2.12 is used unmodified (Louca & Parfrey).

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

* The differential-abundance tab displays the QIIME2 ANCOM-BC2 result imported by the pipeline.
  The upstream step owns the replicate unit, model, natural-log effect sizes and pseudo-count
  sensitivity analysis; the dashboard does not refit a second model or offer a counting-unit switch.
* The sensitivity card shows QIIME2's imported pseudo-count verdicts. The analytic-power card is a
  placeholder pending a validated distribution/simulation; where a card has no rows, it says so in
  words instead of drawing an empty figure.

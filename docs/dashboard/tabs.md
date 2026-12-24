# The tabs

The page is a `navset_tab` of eight top-level tabs; Statistics and Functional analysis
carry sub-tabs of their own (pills and nested tabs, deliberately unlike the main tabs).
Every figure function named below is roxygen-documented in `inst/utils.R` — the generated
reference is in {doc}`reference`.

| tab | drawn by | numbers come from |
| --- | --- | --- |
| Choose libraries | `selection_ui()` / `selection_server()` (`inst/selection.R`) | `samples` — the cohort every other tab reads |
| In these samples | `what_summary()`, `what_organism()` | `samples` at a glance; organism search over `taxa_abundance` |
| Top organisms | `top_organisms_plot()` | `taxa_abundance` summed over the selection (`pipeline/R/figure_sections.R` publishes it) |
| QC | `flow_plot()`, `depth_plot()`, `yield_plot()`, `failed_plot()`, `nanodrop_plot()`, `step_log()`, `qc_flags()`, `qc_metrics()` | `pipeline/R/figure_sections.R` — the step logs and the QC tables |
| Information | the reference links (Zotero group, repository) | — |
| Statistics / Phyloseq | `tree_plot()`, `bar_plot()`, `ord_plot()`, `heat_plot()`, `alpha_plot()` | `pipeline/R/figure_sections.R`, `empress/` |
| Statistics / Alpha diversity | `alpha_box_plot()`, `alpha_ci_plot()`, `alpha_heat_plot()`, `alpha_rare_plot()`, `alpha_scatter_plot()`, `alpha_cross_plot()`, `alpha_tests_table()` | `pipeline/R/figure_sections.R` |
| Statistics / Species overview | `sankey_plot()`, `pie_plot()` | `pipeline/run.R composition`, `empress/sankey.py` |
| Statistics / Taxonomy | `tx_stack_plot()`, `tx_heat_plot()`, `tx_prev_plot()`, `tx_richness_plot()`, `tx_species_plot()`, `tx_resolution_plot()`, `tx_taxa_table()` | `pipeline/R/figure_sections.R` |
| Statistics / Differential abundance | `da_volcano_plot()`, `da_power_plot()` (placeholder), `da_bar_plot()`, `da_sensitivity_plot()`, `da_indicator_plot()`, `da_table()` | `da_qiime`, `da_sensitivity`, `indicator_species` |
| Correlations | `cor_heat()`, `cor_part_plot()`, `soil_scatter_plot()`, `soil_corr_heat()` | `pipeline/R/figure_sections.R`, `pipeline/R/analyses.R` (the `soil_correlations` screen), `pipeline/R/inputs.R` (the soil tables) |
| Functional analysis / FAPROTAX annotation | `fa_stack_plot()`, `fa_sample_plot()`, `fa_group_box_plot()`, `fa_coverage_plot()`, `fa_cov_table()` | `pipeline/faprotax.R` (the two FAPROTAX CSVs) |
| Functional analysis / PICRUSt2 predictions | `pic_stack_plot()`, `pic_practice_plot()`, `pic_nsti_plot()`, `pic_sum_table()`, `pic_da_table()` | step 12/12b, from `functional_dataset` (the strat16 pilot) |
| Browse database | `db_catalogue()`, `db_about()`, `db_dictionary()`, `db_fetch()` | the database itself, read-only |

## Choose libraries

The landing tab: the one sample-core selection every other tab reads. Picking a practice or a
date replaces the list with exactly the cores that match; the list is then free to edit by
hand, and the amplicon switch chooses which marker of a core the library-level figures
read. The published tests always cover the whole design, whatever is chosen here.

## In these samples

What the selection holds at a glance, and a search for an organism across the selected
samples: type a taxon, see which of the picked libraries carry it and how much.

## Top organisms

The twenty most abundant organisms of the selected libraries, at the rank the card carries:
the `taxa_abundance` rows of the picked libraries of the marker the amplicon switch is on,
summed over them - the same sum the composition pies pool. Unclassified stays in the ranking,
drawn grey, because it is usually one of the biggest labels; the table behind the figure adds
the lineage and how many of the selected libraries carry each organism.

## QC

Quality control of how the data were produced, from the published step logs. The one tab
where the controls are shared rather than per figure: the numbers, the flags and every
plot have to be graded on the same selection of libraries, or two cards could disagree
about what is in view. The notes sit under the plots rather than in them — a ggplot
caption cannot wrap, so a long one is cut off at the edge of the figure.

## Statistics

The sub-tabs are pills, deliberately unlike the main tabs above them. Phyloseq (the tree,
composition bars, ordination, heat map), Alpha diversity (box plots with the published
tests, intervals, rarefaction, the cross-table), Species overview (the Sankey flows and
the composition pies), Taxonomy (stacked areas, prevalence, richness, rank resolution) and
Differential abundance (the QIIME2 ANCOM-BC2 volcano, a placeholder pending validated power
analysis, robust effect sizes, pseudo-count sensitivity and indicator genera). Each figure reads the same published tables the
pipeline's static PNGs were drawn from, with the controls to pick amplicon and display options
live. There is no dashboard counting-unit switch: the upstream QIIME2 step owns that choice.

## Correlations

What does each factor explain beyond the others: the PERMANOVA/PERMDISP heat map and the
variance-partitioning bars (adjusted R2 per factor with its permutation p), with the
permutation scheme (within block / within sampling date) switchable. And the soil
question as a scatter: does soil chemistry track diversity - one point per library that
carries both a soil measurement and a diversity value, Spearman rho in the annotation,
and a message instead of a frame when the soil tables are not published. And the screen behind it: a heat map of the Benjamini-Hochberg q of every diversity x soil pair (pooled, or adjusted for farming practice and sampling date), with the significant pairs listed beneath and the closest misses shown when nothing clears q < 0.05.

## Functional analysis

FAPROTAX-mapper 2.1 places the SILVA lineages of the 16S feature table onto functional
groups taken from the literature: the function of a genus is inferred from its cultured
relatives, not measured. Version 2 places every OTU phylogenetically, so the whole
community carries a label; what varies is how certain that label is. ITS is not a
prokaryotic marker and has no FAPROTAX annotation.

The PICRUSt2 sub-tab reads what the pipeline publishes (`out/picrust2_abundance.csv`,
`out/picrust2_summary.csv`, `out/da_functional.csv`) and never reruns the prediction. The
published predictions come from the stratified 16S pilot (strat16: 16 of the field's
libraries, 16S only) until the full run has its own step 12; the tab follows the published
table without changing when that happens.

## Browse database

The published tables as they are: the picker lists every table and view of the database,
the about card carries the pipeline's own description of the one in view (the
`data_dictionary`), and the grid and dictionary read straight from
`pipeline/out/database.db`. The browser never recomputes a model and never writes: it
reads through a read-only connection, and its SQL is built only from names the database
itself lists.

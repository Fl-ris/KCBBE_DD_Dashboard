library(shiny)
library(bslib)
library(plotly)

{
  sel_file <- system.file("selection.R", package = "kcbbedashboard")
  sel_file <- if (nzchar(sel_file)) sel_file else "selection.R"
  if (!exists("selection_ui")) source(sel_file, local = FALSE)
}

fig_card <- function(title, id, plot_height, kind = c("plot", "plotly"), footer = NULL, ...) {
    kind <- match.arg(kind)
    out <- if (identical(kind, "plotly")) plotlyOutput else plotOutput
    card(card_header(title),
         card_body(out(id, height = "100%"), ..., min_height = plot_height),
         if (!is.null(footer)) card_footer(footer),
         full_screen = TRUE)
}

#' at the third card, so each figure carries the controls it reads; cards that cannot be
#' filtered carry a line saying why, so the rail is always there and always means the same thing.
fig_row <- function(controls, ..., title = NULL) {
    layout_sidebar(border = FALSE,
                   sidebar = do.call(sidebar, c(list(title = title, width = 235,
                                                     open = "always"), controls)),
                   ...)
}


ui <- page_fluid(
    tags$head(tags$style(HTML("
        /* Bootstrap gives every .table width:100%, which squeezes the QC tables into the card: a
           library id breaks over three lines and a row becomes a paragraph. Those tables carry one
           text column each and are meant to scroll sideways instead, so they keep natural width. */
        #qc_steps table.dataTable, #qc_flags table.dataTable, #al_tests table.dataTable,
        #tx_taxa table.dataTable, #da_table table.dataTable, #db_dict table.dataTable {
            width: max-content !important;
            min-width: 100%;
        }

        /* The sub-tabs are a second level and must not read as one more main tab: the main row
           keeps the underline, the sub-tabs become pills on their own band, inset and lighter. */
        .nav-tabs { border-bottom: 2px solid #dee2e6; }
        .nav-tabs > .nav-item > .nav-link { font-weight: 600; }
        .nav-pills {
            width: fit-content;
            margin: 1rem 0 .35rem .25rem;
            padding: .3rem .35rem;
            background: rgba(33, 37, 41, .05);
            border-radius: .65rem;
        }
        .nav-pills > .nav-item > .nav-link {
            border: 0;
            border-radius: .45rem;
            padding: .3rem .9rem;
            color: #495057;
            font-size: .95rem;
        }
        .nav-pills > .nav-item > .nav-link.active { background: #0d6efd; color: #fff; }

        /* One card per figure with its controls beside it, so a figure is never read with its
           sliders scrolled off the top of the tab. A rail also stays put while a tall card scrolls
           past it, which is the whole point of putting the controls beside the figure: align-items
           has to stop stretching the rail to the card's height or sticky can do nothing. */
        .bslib-sidebar-layout { align-items: start; }
        .bslib-sidebar-layout > .sidebar {
            position: sticky; top: .5rem;
            max-height: calc(100vh - 1rem); overflow-y: auto;
        }
        .sidebar { border-right: 1px dashed #dee2e6; }

        /* bslib clips card contents with overflow:auto, which traps a dropdown inside its own
           card: the option list becomes a tiny scroll window behind the card edge. Cards and
           rails that hold a dropdown stop clipping; the list floats above what follows. */
        .bslib-card:has(.selectize-control) { overflow: visible; }
        .bslib-card > .card-body:has(.selectize-control) { overflow: visible; }
        .bslib-sidebar-layout > .sidebar:has(.selectize-control) { overflow: visible; }
        .selectize-dropdown { z-index: 1080; }

    "))),
    # The info buttons of every lookup table post their payload as one Shiny event input; the
    # modal they open is built server-side (inst/lookup.R).
    tags$script(HTML("
        $(document).on('click', '.dossier-btn', function() {
            var $b = $(this);
            Shiny.setInputValue('dossier',
                {kind: $b.data('kind'), label: $b.data('label'),
                 amp: $b.data('amp'), note: $b.data('note')},
                {priority: 'event'});
        });
    ")),
    headerPanel("Dubbele Dijk Datadashboard"),
    # Which cores the library-level figures are drawing right now (rendered by server.R).
    uiOutput("cohort_banner"),
    navset_tab(
        # The landing tab: the one sample selection every other tab reads (inst/selection.R).
        nav_panel("Choose libraries",
                  selection_ui("sel")),

        nav_panel("In these samples",
 
            card(card_header("Search for an organism in the selected samples"),
                 card_body(layout_columns(
                     col_width = 5,
                     textInput("what_term", "Name, or part of it:",
                               placeholder = "genus, family, species etc."))),
                 card_footer(p(class = "small text-muted",
                   "Every taxon of any rank whose label or lineage contains the name, with its share",
                   "of each selected library. Searching a genus also lists the named species below it."
                   ))),

            card(card_header("Matches in the selected libraries"),
                 DT::DTOutput("what_organism"),
                 full_screen = TRUE),

            card(card_header("Selected libraries at a glance"),
                 DT::DTOutput("what_summary"),
                 card_footer(p(class = "small text-muted",
                   "Both markers of every selected core: depth, richness, Shannon and the most",
                   "abundant genus. Diversity numbers are computed at the shared rarefied depth; a",
                   "library set aside for too few reads has none.")),
                 full_screen = TRUE),
        ),

        nav_panel(
            "Top organisms",

            # The cohort's own composition: the pipeline publishes taxa_abundance per sample and
            # this tab sums it over the picked libraries of the marker the amplicon switch is on -
            # the same sum the composition pies pool over the selection. Unclassified stays in the
            # ranking, in grey: it is usually one of the biggest labels, and a bar that is no name
            # should not hide the names behind it.
            fig_row(list(
                selectInput("topo_rank", "Taxonomic rank:",
                            c("genus", "family", "order", "class", "phylum")),
                sliderInput("topo_n", "Organisms drawn:", 5, 50, 20, step = 1)
            ), fig_card("Most abundant organisms in the selected libraries", "topo_org", "620px",
                        footer = p(class = "small text-muted",
                        "The share each organism carries of all reads the selected libraries have",
                        "at this rank, most abundant on top. The figure follows the marker the",
                        "amplicon switch is on and the cores picked on the Choose libraries tab;",
                        "the grey bar is 'unclassified' - reads whose lineage the reference does",
                        "not name, kept in the ranking because it is usually one of the biggest",
                        "labels. The table below carries the same organisms with their lineage and",
                        "how many of the selected libraries carry each."))),

            card(card_header("The organisms behind the figure",
                             downloadButton("topo_csv", "Download the full rank (CSV)")),
                 DT::DTOutput("topo_table"),
                 card_footer(p(class = "small text-muted",
                   "The rows of the figure at the rank and count chosen above; the download gives",
                   "the whole rank for this marker, not only the rows on screen.")),
                 full_screen = TRUE),
        ),

        nav_panel(
            "QC",

                # Quality control of how the data were produced, from pipeline/out/database.db.
                # The one place where the controls are shared rather than per figure: the numbers,
                # the flags and every plot here have to be graded on the same selection of libraries,
                # or two cards could disagree about what is in view. The notes sit under the plots
                # rather than in them: a ggplot caption cannot wrap, so a long one is cut off at the
                # right edge of a narrow card. The choices repeat what inst/utils.R documents for the
                # QC functions - ui.R is read before utils.R.
                page_sidebar(title = "Quality control of the libraries:",
                                             sidebar=(list(
                                                 radioButtons("qc_drop", "Libraries excluded for too few reads:",
                                                              c("keep them in view" = "keep",
                                                                "hide them" = "hide")),
                                                 checkboxInput("qc_log", "Logarithmic depth axis",
                                                               TRUE),
                                                 selectInput("qc_sort", "Order the libraries by:",
                                                             c("depth" = "depth",
                                                               "the field's own order" = "name")),
                                                 sliderInput("qc_band", "A260/280 a pure extract sits in:",
                                                             1.4, 2.2, c(1.80, 2.00), step = 0.01),
                                                 sliderInput("qc_a230", "A260/230 minimum:",
                                                             0, 3, 1.8, step = 0.1),
                                                 selectInput("qc_sev", "Which libraries to list:",
                                                             c("every library" = "all",
                                                               "only those with a flag" = "flagged",
                                                               "only the serious ones" = "error"))
                                             )),

                                             uiOutput("qc_metrics"),

                                             fig_card("Read flow, from import to the shared depth",
                                                      "qc_flow", "380px",
                                                      footer = p(class = "small text-muted",
                    "How many reads are left after each stage of preparing the data, added up over the libraries shown. Before the reads are cleaned they come in pairs, after it as single reads, so the bars are a sequence of counts and not one running total. The ITSxpress trim cuts the fungal marker out of a read and exists for ITS only, so for the other amplicons that stage simply repeats the bar before it - nothing was lost there. The last bar is the rarefied depth: the number every diversity figure works from.")),

                                             fig_card("Sequencing depth per library", "qc_depth",
                                                      "460px",
                                                      footer = p(class = "small text-muted",
                    "Bars: how many read pairs each library started with. Black outline: how many were left after the reads had been denoised and filtered, so the gap between a bar top and its outline is what that cleaning cost. A library that falls under the dashed line cannot be rarefied to the shared depth and is left out of the diversity figures. Grey bars are the 2024 baseline libraries, which belong to neither farming practice. The ITS libraries span four orders of magnitude, which is what the logarithmic switch is for.")),

                                             fig_card("Yield per stage", "qc_yield", "400px",
                                                      footer = p(class = "small text-muted",
                    "The share of its own input that a library kept at every stage of being prepared. DADA2, the step that turns raw reads into real sequences, keeps about half of them. The step-08 filter that throws out anything off-target keeps nearly all of the 16S and 18S-eukaryote reads, drops about a quarter of the ITS reads (plant ITS2 and other off-target material) and nearly all of the 18S-nematode reads - nematode DNA is a small share of the total, which is what that filter isolates. A stage missing from a panel is one that does not exist for that amplicon, not one that failed.")),

                                             fig_card("Failed libraries and the shared depth",
                                                      "qc_failed", "400px",
                                                      footer = p(class = "small text-muted",
                    "A library left with fewer reads than the shared depth cannot supply the subsample every library is drawn from, so it is excluded and carries no diversity numbers at all. Everything kept is then rarefied down to the depth of the thinnest library kept - so one very shallow library makes every other library shallower as well. Switch to hiding the excluded libraries to see the depth of what remains: that is what every other part of the dashboard works from.")),

                                             fig_card("Laboratory QC of the DNA extracts",
                                                      "qc_nanodrop", "460px",
                                                      footer = p(class = "small text-muted",
                    "Nanodrop readings of the gDNA extracts, which say how clean the extracted DNA is. One field sample provided two libraries but only one extract, so these points are extracts and not libraries. The readings of the PCR product that actually went into the sequencer are a different pair, and most libraries do not have a usable one - which is why purity is reported here but is never a reason to exclude a library. The green band and the dashed line come from the sliders above, so this panel and the list under it always grade on exactly the same numbers.")),

                                             card(
                                                 card_header("QC log per stage"),
                                                 DT::DTOutput("qc_steps"),
                                                 card_footer(p(class = "small text-muted",
                    "What each stage of preparing the data reported about itself: reads in, reads out, the share kept, how many distinct sequences survived, and what the stage did. The stages are numbered in the order the data were processed; the early ones count read pairs and the later ones single reads, so those two columns are not one running total. Two stages move no reads at all: one is the decision about how short to truncate the reads, the other only names sequences without removing any. The differential-abundance stage is a result rather than a quality check, so it lives under Statistics instead.")),
                                                 full_screen = TRUE
                                             ),

                                             card(
                                                 card_header("Libraries and their QC flags",
                                                             downloadButton("qc_flags_csv",
                                                                            "Download the flags (CSV)")),
                                                 DT::DTOutput("qc_flags"),
                                                 card_footer(p(class = "small text-muted",
                    "Every library shown with the flags it carries, most serious first. An error is a library that was excluded; a warning is a library that was kept but should be read with care; info means a measurement is missing. The A260/280 band and the A260/230 line are the sliders above, so this list and the purity panel always move together. The two depth flags follow different rules and are not a ladder: the error is a library under the shared depth its amplicon is rarefied to, which is what leaves it without diversity numbers, and the warning is a library that was kept but sits under a quarter of the median depth of the libraries shown - its own read count is atypical, and when it is the thinnest in view, the shared depth every library is drawn from comes out of it. That median is the one of the libraries currently in view, so filtering this tab narrows the yardstick.")),
                                                 full_screen = TRUE
                                             )
                ),
        ),
        nav_panel(
            "Information",

                # The references, moved here from a top-level menu of their own: two links did not
                # carry a tab, and a reader who wants to know what these data rest on is already on
                # the tab that says where they come from. Both open in a new tab, because leaving
                # this dashboard to follow a link loses the figure a reader was looking at.
                card(
                    card_header("References"),
                    p("The reference set of the project, in a shared Zotero group:", tags$br(),
                      a("Zotero", href = "https://www.zotero.org/groups/6709354/kcbbe_dubbele_dijken",
                        target = "_blank", rel = "noopener")),
                    p("The Github repository for this dashboard:", tags$br(),
                      a("Shiny", href = "https://github.com/Fl-ris/KCBBE_Datadashboard",
                        target = "_blank", rel = "noopener"))
                )
        ),
        nav_panel(
            "Statistics",

                # The sub-tabs are pills, deliberately unlike the main tabs above them.
                tabsetPanel(
                    type = "pills",
                    tabPanel("Phyloseq",

                        # Every card here reads the published ASV table through phyloseq at the
                        # amplicon picked on the Choose libraries tab; only the diversity card
                        # carries a control of its own (the metric).
                        fig_card("Phylogeny of the most abundant ASVs", "community_tree",
                                 "640px"),

                        fig_card("Composition per library", "community_bar", "540px"),

                        fig_card("Ordination of the libraries", "community_ord", "520px"),

                        fig_card("Most abundant ASVs per library", "community_heat", "760px"),

                        fig_row(list(
                            selectInput("cma_metric", "Diversity metric:",
                                        c("Shannon", "Evenness", "Observed features",
                                          "Faith's PD"))
                        ), fig_card("Alpha diversity per library", "community_alpha", "460px"))
                    ),

                    tabPanel("Alpha diversity",

                        # The pipeline draws one PNG per
                        # amplicon, grouping variable and rarefaction grouping; here each figure has
                        fig_row(list(
                            checkboxGroupInput("alb_metrics", "Diversity metrics:",
                                               c("Shannon", "Evenness", "Observed features",
                                                 "Faith's PD"),
                                               selected = c("Shannon", "Evenness",
                                                            "Observed features", "Faith's PD")),
                            selectInput("alb_group", "Group the libraries by:",
                                        c("farming practice" = "farming_practices",
                                          "sampling date" = "sampling_date",
                                          "covered crop" = "covered_crop",
                                          "block" = "block")),
                            checkboxInput("alb_points", "Show the individual libraries", TRUE)
                        ), fig_card("Alpha diversity per group", "al_box", "640px",
                                    footer = uiOutput("al_box_note"))),

                        fig_row(list(
                            checkboxGroupInput("alc_metrics", "Diversity metrics:",
                                               c("Shannon", "Evenness", "Observed features",
                                                 "Faith's PD"),
                                               selected = c("Shannon", "Evenness",
                                                            "Observed features", "Faith's PD"))
                        ), fig_card("Mean with a 95% interval, per date and farming practice", "al_ci",
                                    "560px",
                                    footer = p(class = "small text-muted",
                    "The published date x farming-practice cells - the comparison the farming question is actually made on - narrowed to the dates and practices among the selected cores. The n beside a point and its interval are the published whole-design values, not what is in view."))),

                        card(
                            card_header("Every alpha test published for this data",
                                        downloadButton("al_tests_csv", "Download the tests (CSV)")),
                            # fillable = FALSE: a plot and a table under it stack at their own
                            # heights instead of fighting over the card
                            card_body(plotOutput("al_heat", height = "420px"),
                                      DT::DTOutput("al_tests"), fillable = FALSE),
                            card_footer(p(class = "small text-muted",
                    "Each square answers one question: do these groups differ on this metric? Green means no clear difference was found, red means a clear one was, and the number in the square - the p-value - says how sure that is. So the deep green in a column is not a statement about colour or about sampling: it is a scale of certainty only. The table underneath lists the same tests with the number of libraries behind each one, the size of the difference and a note on what the p-value is worth.")),
                            full_screen = TRUE
                        ),

                        fig_row(list(
                            checkboxGroupInput("alr_metrics", "Diversity metrics:",
                                               c("Shannon", "Evenness", "Observed features",
                                                 "Faith's PD"),
                                               selected = c("Shannon", "Evenness",
                                                            "Observed features")),
                            selectInput("alr_group", "Group the curves by:",
                                        c("sampling date" = "sampling_date",
                                          "farming practice" = "farming_practices")),
                            checkboxInput("alr_band", "Band: +/- 1 SD over the iterations", TRUE)
                        ), fig_card("Rarefaction curves: how complete the picture is", "al_rare",
                                    "640px",
                                    footer = p(class = "small text-muted",
                    "How complete the picture is at a given depth. Each line is built by taking repeated subsamples of growing size from the libraries of a group and measuring every subsample; the shaded band is the usual spread of those values. Read the shape and not the height: a line that is still rising where the dashed line stands means that metric still counts how deeply the libraries were read as much as how varied the soil is, so richness comparisons at that depth come with a caveat. Faith's PD needs a phylogeny: 16S and both 18S targets have one, while ITS varies too much in length across fungi to align, so its libraries carry no Faith's PD."))),

                        fig_card("Richness against Shannon", "al_scatter", "620px",
                                    footer = p(class = "small text-muted",
                    "One dot per library, grouped by the crop that grew there, because the crop decides how much of a sample falls to a handful of dominant ASVs. Inside a panel the two metrics lie close to a single line: for these libraries observed features (how many kinds) and Shannon (how evenly they are spread) are very nearly the same measurement, so a difference found in one is not separate evidence in the other. Seven of the eight crop groups were sampled on one date only, so a crop here is mostly also a date. The dashed lines only follow the dots of their own panel and carry no uncertainty band.")),

                        fig_card("Diversity across the markers side by side", "al_cross",
                                    "420px",
                                    footer = p(class = "small text-muted",
                    "Shannon of every marker's libraries among the selected cores - this figure always draws all of them, because its whole point is the gap between the markers, so the amplicon switch above does not apply to it. Each panel is one amplicon and holds one box per farming practice beside the others, and all panels share one Shannon scale. Do not compare that gap with a difference between practices: the markers were read, filtered and truncated differently, so their levels differ for technical reasons. What does carry over from one to the other is the shape of the spread within an amplicon."))
                    ),

                    tabPanel("Species overview",

                        fig_row(list(
                            sliderInput("tsk_top", "Top taxa:", 5, 60, 25, step = 5)
                        ), fig_card("Taxonomy flows, % of the reads of the selection", "tax_sankey",
                                    "720px", kind = "plotly")),

                        fig_row(list(
                            sliderInput("tpi_top", "Top taxa:", 5, 60, 25, step = 5)
                        ), fig_card("Composition of the selection", "tax_pie", "460px",
                                    kind = "plotly"))
                    ),

                    tabPanel("Taxonomy",

                        # taxonomy.R: every card draws the
                        # libraries picked on the Choose libraries tab at the chosen amplicon, and
                        # carries its own rank and its own number of named taxa. The pooled,
                        # prevalence and resolution figures are published once per amplicon, and
                        # their rails say so, because a filter that moves nothing is worse than no
                        # filter.
                        fig_row(list(
                            selectInput("txst_rank", "Taxonomic rank:",
                                        c("genus", "family", "order", "class", "phylum")),
                            sliderInput("txst_top", "Taxa kept by name:", 5, 40, 12, step = 1)
                        ), fig_card("Composition per library", "tx_stack", "900px",
                                    footer = uiOutput("tx_stack_note"))),

                        fig_row(list(
                            selectInput("txhe_rank", "Taxonomic rank:",
                                        c("genus", "family", "order", "class", "phylum")),
                            sliderInput("txhe_top", "Taxa as rows:", 5, 50, 30, step = 5)
                        ), fig_card("The most abundant taxa over the libraries", "tx_heat", "820px",
                                    footer = p(class = "small text-muted",
                    "One tile is the read share of one taxon in one library, on a logarithmic colour ramp - so a pale tile is a small share and not nothing, and a blank tile is a taxon with no read at all in that library, which says something about that library's depth rather than about the soil. The libraries keep the field's own order and each strip holds one farming practice, so a vertical band that runs straight through every library is a taxon that does not care how the field is farmed."))),

                        fig_row(list(
                            selectInput("txpr_rank", "Taxonomic rank:",
                                        c("genus", "family", "order", "class", "phylum")),
                            sliderInput("txpr_label", "Taxa labelled:", 0, 25, 12, step = 1)
                        ), fig_card("How common is each taxon?", "tx_prev", "540px",
                                    footer = p(class = "small text-muted",
                    "Detection frequency against mean relative abundance for every taxon of this amplicon, the most abundant labelled. Taxa that are present in nearly every library but rarely abundant drive most composition tests, because a change in something that is everywhere is a change in the community; the ones in the upper right are the ones a dashboard should show first. Marker size is total reads and is never a farming practice. The whole published table is drawn, so no filter applies here either."))),

                        fig_card("Genus richness per library", "tx_richness", "460px",
                                    footer = p(class = "small text-muted",
                    "How many genera had at least one read in a library, by practice and sampling date. It is counted before the libraries were rarefied to one shared depth, so a deeper-sequenced library sees more genera: read the rarefied observed features on the alpha diversity tab before reading a richness difference out of this figure. Grey is the 2024 baseline, which belongs to neither farming practice.")),

                        fig_card("The most abundant fungal species", "tx_species", "620px",
                                    footer = p(class = "small text-muted",
                    "Species-level read counts for the fungal marker only - this card needs ITS on the Choose libraries tab, because the bacterial and 18S references name no taxon below genus. A name with an (indet.) suffix is a UNITE placeholder, and 'sp' and 'Incertae sedis' names count as unresolved, so most fungal lineages stop at genus or at an unnamed hypothesis - a species bar here is a claim about a sequence, not about a known fungus. Bar colours are families; a grey bar is a species UNITE gives no family for.")),

                        fig_row(list(
                            p(class = "small text-muted",
                              "No filters: this figure compares the markers, so every amplicon
                               of the database is always drawn.")
                        ), fig_card("How deep does the taxonomy get resolved?", "tx_resolution",
                                    "460px",
                                    footer = p(class = "small text-muted",
                    "How many taxa carry a label at each rank, coloured by the deepest rank that lineage actually reaches - the colours say nothing about farming and are not the practice colours. Every marker is always drawn, because the comparison between them is the point: much of the ITS material resolves only to family, order or an unnamed UNITE hypothesis, and the 18S-nematode table is small enough to be mostly names, which is why the composition figures are read at genus or family and not at species."))),

                        fig_row(list(
                            selectInput("txta_rank", "Taxonomic rank:",
                                        c("genus", "family", "order", "class", "phylum"))
                        ), card(
                            card_header("Every taxon published for this rank",
                                        downloadButton("tx_taxa_csv", "Download the taxa (CSV)")),
                            DT::DTOutput("tx_taxa"),
                            card_footer(p(class = "small text-muted",
                    "The rows every figure on this tab is drawn from: how many sequences carry a name, in how many libraries it turned up, what share of the reads it carries, and how deep its lineage was classified. The download gives the whole rank for this amplicon, not only the rows on screen.")),
                            full_screen = TRUE
                        ))
                    ),

                    tabPanel("Differential abundance",

                        # QIIME2 ANCOM-BC2 owns the model, replicate unit and sensitivity analysis.
                        # The cards below only display the published rows and derived power table.
                        fig_row(list(
                            sliderInput("davo_label", "Genera labelled:", 0, 15, 8, step = 1)
                        ), fig_card("QIIME2 ANCOM-BC2 volcano", "da_volcano",
                                    "560px",
                                    footer = p(class = "small text-muted",
                    "Each point is one genus in the imported regenerative-versus-conventional contrast. The horizontal position is the ANCOM-BC2 natural-log fold change (exp(LFC) is the fold change), and the height is -log10(q). Vermillion marks QIIME2's robust significance flag: q < 0.05 and the pseudo-count sensitivity check passed. The dashboard does not shrink effects or refit the model."))),

                        fig_row(list(
                            p(class = "small text-muted",
                              "Analytic power is calculated from the ANCOM-BC2 standard errors published by QIIME2. It is not a simulation or a second model fit.")
                        ), fig_card("ANCOM-BC2 detectable effects", "da_power", "480px",
                                    footer = p(class = "small text-muted",
                    "For the contrast recorded in `power_mde`, the curves show analytic power at assumed fold changes, using the reported natural-log LFC standard errors. The median-standard-error curve represents a typical genus; the other curve averages power over the tested lineages. The vertical line marks the configured-target minimum detectable effect (80% by default). The raw-p threshold is conservative relative to the BH adjustment published by QIIME2."))),

                        fig_row(list(
                            p(class = "small text-muted",
                              "Only genera with QIIME2's robust significance flag are shown.")
                        ), fig_card("ANCOM-BC2 significant effects", "da_bar", "520px",
                                    footer = p(class = "small text-muted",
                    "Bars show the imported natural-log LFC and whiskers show lfc +/- 1.96 standard errors. Positive values are higher in regenerative farming and negative values are higher in conventional farming. These are the imported ANCOM-BC2 estimates; no shrinkage is applied."))),

                        fig_row(list(
                            p(class = "small text-muted",
                              "The sensitivity verdicts are imported from the QIIME2 pseudo-count analysis.")
                        ), fig_card("ANCOM-BC2 pseudo-count sensitivity", "da_sensitivity", "480px",
                                    footer = p(class = "small text-muted",
                    "Among estimable primary genera, the categories distinguish those that did not clear q < 0.05, those that cleared q but did not pass the pseudo-count sensitivity check, and those passing both. Non-estimable rows are excluded from this denominator. The significant flag is QIIME2's diff_robust result, not a separate dashboard test."))),



                        fig_row(list(
                            sliderInput("dain_top", "Bars per practice:", 2, 10, 6, step = 1)
                        ), fig_card("Genera faithful to one farming practice", "da_indicators",
                                    "700px",
                                    footer = p(class = "small text-muted",
                    "IndVal.g per genus, coloured by the practice it indicates. The value is high only when a genus is both comparatively abundant in that practice and found in most of that practice's plot x date units, so it is a different claim from a fold change - and it survives when no fold change clears the multiple-testing threshold. The two panels permute the practice labels differently, within a sampling date and within a block, which is the difference between 'this genus separates the practices however you slice the trial' and 'it separates them inside a block, where date and place are held'. The p-values stand next to the bars because with a handful of units the resolution floor is part of the reading: a p at the floor means the genus beat every arrangement the restriction allows, and a p just above it may mean only that the trial is small. A shorter bar list is the slider in this rail, not a practice without indicators."))),

                        fig_row(list(
                            p(class = "small text-muted",
                              "The complete imported genus-level farming contrast for the selected amplicon.")
                        ), card(
                            card_header("Every genus the model tested",
                                        downloadButton("da_table_csv",
                                                       "Download the contrast (CSV)")),
                            card_body(DT::DTOutput("da_table"), uiOutput("da_methods"),
                                      fillable = FALSE),
                            full_screen = TRUE
                        ))
                    ),
                )
        ),
        nav_panel("Correlations",

            # The two published multivariate tables of the pipeline, drawn here and never refit:
            # beta_tests (PERMANOVA / PERMDISP per factor and distance) and beta_partition (the
            # adjusted R2 of each factor in the redundancy analysis, permuted within block or date).
            fig_row(list(
                selectInput("cor_test", "Test:",
                            c("PERMANOVA (location)" = "PERMANOVA",
                              "PERMDISP (spread)" = "PERMDISP"))
            ), fig_card("Which factor shifts the community?", "cor_heat", "480px",
                        kind = "plotly",
                        footer = p(class = "small text-muted",
                "Each cell is one p-value for that factor at that distance: a low (red) p means the communities of the groups sit apart, a high (green) one means no difference was found. Hover for the test statistic and n, and switch to PERMDISP to check whether a low PERMANOVA p is a shift in location or only a difference in spread."))),

            fig_row(list(
                # the choices repeat COR_MODELS and COR_SCHEMES of inst/utils.R: ui.R is read
                # before utils.R is sourced (see the note at the top of this file)
                selectInput("corp_model", "Model:",
                            c("core (date + block + practice)" = "core",
                              "without block" = "no_block",
                              "with covered crop" = "with_crop",
                              "with technical covariates" = "with_technical")),
                selectInput("corp_sch", "Permutations:",
                            c("within block" = "within_block",
                              "within sampling date" = "within_date"))
            ), fig_card("What does each factor explain beyond the others?", "cor_part",
                        "480px", kind = "plotly",
                        footer = p(class = "small text-muted",
                "Each bar is the share of the community (adjusted R2) that one factor explains while the other factors of the model are held in, with its permutation p on the bar. Soil communities rarely explain more than a few percent, so compare the bars with each other rather than with 1."))),

            fig_row(list(
                # the choices repeat SOIL_METRICS and SOIL_VARS of inst/utils.R: ui.R is read
                # before utils.R is sourced (see the note at the top of this file)
                selectInput("soil_metric", "Diversity metric:",
                            c("Shannon" = "shannon",
                              "Observed features" = "observed_features",
                              "Faith's PD" = "faith_pd",
                              "Genera observed" = "n_genera_observed")),
                selectInput("soil_var", "Soil variable:",
                            c("Moisture (%)" = "moisture_pct", "Ash (%)" = "ash_pct",
                              "As (mg/kg)" = "As", "Bi (mg/kg)" = "Bi", "Ca (mg/kg)" = "Ca",
                              "Cd (mg/kg)" = "Cd", "Co (mg/kg)" = "Co", "Cr (mg/kg)" = "Cr",
                              "Cu (mg/kg)" = "Cu", "In (mg/kg)" = "In", "K (mg/kg)" = "K",
                              "Mg (mg/kg)" = "Mg", "Mn (mg/kg)" = "Mn", "Na (mg/kg)" = "Na",
                              "Ni (mg/kg)" = "Ni", "P (mg/kg)" = "P", "Pb (mg/kg)" = "Pb",
                              "Sc (mg/kg)" = "Sc", "Y (mg/kg)" = "Y", "Zn (mg/kg)" = "Zn"))
            ), fig_card("Does soil chemistry track diversity?", "soil_scatter", "480px",
                        kind = "plotly",
                        footer = p(class = "small text-muted",
                "One point per library that carries both a diversity value and a soil measurement: x is the soil variable (moisture and ash on the wet weight as delivered, elements in mg/kg wet weight as delivered - not dry-weight normalised), y the diversity metric of the selected amplicon, colour the farming practice. The annotation is the Spearman rank correlation over the libraries drawn; with a few dozen points a p near 0.05 is a hint, not a result."))),

            fig_row(list(
                # the strata are the pipeline soil_correlations table's own: pooled, and adjusted
                # for the design's two soil-relevant confounders (farming practice, sampling date)
                selectInput("soilcorr_stratum", "Adjust for:",
                            c("practice + sampling date (adjusted)" = "adjusted",
                              "nothing (pooled)" = "pooled"))
            ), fig_card("Which soil x diversity correlations survive correction?", "soil_corr_heat", "520px",
                        kind = "plotly",
                        footer = p(class = "small text-muted",
                "One cell per diversity metric x soil variable pair for the selected amplicon: the Benjamini-Hochberg q of the Spearman correlation, on the same red-low / green-high scale as the PERMANOVA heatmap above. 'Adjusted' residualises farming practice and sampling date out, so a cell reflects the soil-diversity association beyond the design; 'pooled' is the raw correlation the scatter above draws. Hover for rho, p, q and n; empty cells are pairs the pipeline could not test - an element column the lab left blank, or a metric the amplicon lacks."))),

            card(
                card_header("Significant soil x diversity pairs"),
                card_body(DT::DTOutput("soil_corr_table"), fillable = FALSE),
                card_footer(p(class = "small text-muted",
                "The pairs at BH q < 0.05 for the selected amplicon and stratum; when none reaches it, the closest misses are listed instead, so an empty result is visible rather than silent. With 26-43 libraries and 80 tests per family the detectable effect is around |rho| 0.45, so a null here is the expected shape of the answer, not a failure.")),
                full_screen = TRUE
            )
        ),
        nav_panel("Functional analysis",
            navset_tab(

                nav_panel("FAPROTAX annotation",

            # FAPROTAX functional annotation of the 16S libraries: the app reads the published
            # CSVs of pipeline/faprotax.R and never reruns the annotation. v2 labels the whole
            # community, so the card beside the figures reports how uncertain those labels are.
            card(card_header("Reading this tab"),
                 p(class = "small text-muted",
                   "FAPROTAX-mapper 2.1 places the SILVA lineages of the 16S feature table onto ",
                   "functional groups taken from the literature: the function of a genus is inferred from ",
                   "its cultured relatives, not measured. Version 2 places every OTU phylogenetically, so ",
                   "the whole community carries a label; what varies is how certain that label is ",
                   "(per library in the last card): shares are computed over the labelled reads unless ",
                   "a card says otherwise. ITS is not a prokaryotic marker and has no FAPROTAX annotation.")),

            fig_row(list(
                selectInput("fas_norm", "Shares of:",
                            c("labelled reads" = "labelled", "all filtered reads" = "filtered")),
                sliderInput("fas_top", "Groups drawn as themselves:", 5, 20, 10)
            ), fig_card("Functional groups per farming practice", "fa_stack", "440px",
                        footer = p(class = "small text-muted",
                        "Mean share of each group over the libraries of a practice; the rest folds into 'other'. Compare the practices with each other, not with 1."))),

            fig_row(list(
                selectInput("fams_norm", "Shares of:",
                            c("labelled reads" = "labelled", "all filtered reads" = "filtered")),
                sliderInput("fams_top", "Groups drawn as themselves:", 5, 20, 10)
            ), fig_card("Functional groups per library", "fa_samples", "560px",
                        footer = p(class = "small text-muted",
                        "One stacked bar per library of the selection on the Choose libraries tab, faceted by practice and kept in field order."))),

            fig_row(list(
                # choices filled by the server: the most abundant groups, top five preselected
                selectInput("fag_groups", "Groups:", choices = NULL, multiple = TRUE),
                selectInput("fag_norm", "Shares of:",
                            c("labelled reads" = "labelled", "all filtered reads" = "filtered"))
            ), fig_card("Group shares per library, by practice", "fa_groups", "440px",
                        footer = p(class = "small text-muted",
                        "Each panel is one FAPROTAX group: boxes span the libraries of a practice, dots are individual libraries. This draws the published table; it is not a test."))),

            fig_row(list(),
                     fig_card("How certain are the labels?", "fa_coverage", "440px",
                              footer = p(class = "small text-muted",
                              "FAPROTAX 2 labels every OTU, so coverage is 100% everywhere; this card shows instead the share of each library's filtered reads whose OTU carries no function with a confident probability (best p < 0.9). A high share makes every share above a share resting on uncertain inference.")),
                     card(card_header("Confidence per library"),
                          DT::DTOutput("fa_cov_table")),
                     card(card_header("Look up a group on the web"),
                          selectInput("fa_lookup", "Functional group:", NULL),
                          actionButton("fa_lookup_go", "Open dossier",
                                       class = "btn-primary btn-sm mt-2"),
                          card_footer(p(class = "small text-muted",
                            "FAPROTAX groups have no database page of their own; the dossier links",
                            "the group to the project pages and to its literature."))))),

                nav_panel("PICRUSt2 predictions",

            # PICRUSt2 predicts functional abundances from the 16S markers themselves (step 12 of
            # the dataset pipeline); the app reads what the KCBBE_Datadashboard pipeline publishes
            # (out/picrust2_abundance.csv, out/picrust2_summary.csv, out/da_functional.csv) and
            # never reruns the prediction. The full run has run step 12/12b on its 83 16S libraries;
            # the tab follows whatever the published tables carry.
            card(card_header("Reading this tab"),
                 p(class = "small text-muted",
                   "PICRUSt2 places the 16S ASVs on the reference tree and reads the functional",
                   "content of their relatives: KEGG orthologues (KO), EC numbers and pathway",
                   "abundances are predicted, not measured. The published predictions below come",
                   "from the full run's step 12/12b on the field's 83 16S libraries; the tab",
                   "follows the published table without changing.")),

            fig_row(list(
                selectInput("pic_marker", "Predicted by:",
                            c("KEGG orthologues (KO)" = "ko",
                              "EC numbers" = "ec", "Pathways" = "pathway")),
                sliderInput("pic_top", "Markers drawn as themselves:", 5, 30, 10)
            ), fig_card("Predicted function per library", "pic_stack", "560px",
                        footer = p(class = "small text-muted",
                        "One stacked bar per library, faceted by farming practice and kept in field order: the share of that library's predicted abundance carried by each marker, the rest folded into 'other'. Markers are identifiers (K02588, EC:1.14.99.-, PWY-...); the nitrogen card below names the ones that matter here."))),

            fig_row(list(
                selectInput("pic_practice_marker", "Predicted by:",
                            c("KEGG orthologues (KO)" = "ko",
                              "EC numbers" = "ec", "Pathways" = "pathway")),
                sliderInput("pic_practice_top", "Markers drawn as themselves:", 5, 30, 10)
            ), fig_card("Predicted function per farming practice", "pic_practice", "440px",
                        footer = p(class = "small text-muted",
                        "Mean share of each marker over the libraries of a practice. The practices differ in how many libraries they carry, so compare the practices with each other, not with 1."))),

            fig_row(list(),
                     fig_card("How much of the prediction is trustworthy?", "pic_nsti", "440px",
                              footer = p(class = "small text-muted",
                              "NSTI scores how well each ASV's placement on the reference tree matches the tree's own expectation; above 2.0 the prediction is noise and step 12 dropped those ASVs. The bar shows each library's read-weighted NSTI against that cut-off - everything under it, so the predictions rest on well-placed markers.")),
                     card(card_header("Step-12 summary"),
                          DT::DTOutput("pic_sum_table"))),

            card(card_header("Nitrogen-cycle differential abundance"),
                 card_body(
                     selectInput("pic_da_term", "Contrast:",
                                 c("Farming (regenerative vs conventional)" = "farming_practices",
                                   "Sampling date" = "sampling_date")),
                     DT::DTOutput("pic_da_table"), min_height = "300px"),
                 card_footer(p(class = "small text-muted",
                 "ANCOM-BC2 over the predicted nitrogen-cycle KO abundances (step 12b): one row per KO, regenerative vs conventional, with the gene and process from the KO table. The full run tested the same 20 KOs on the field's 83 16S libraries and found none significant at q < 0.05 - this table is that null result, with the effect sizes and intervals, not a showcase.")),
                 full_screen = TRUE),
                )
            )
        ),

        nav_panel("Browse database",
            # The published tables as they are: the picker lists every table and view of the
            # database, the about card carries the pipeline's own description of the one in view,
            # and the grid and dictionary read it straight from pipeline/out/database.db. The
            # browser never recomputes a model and never writes: it reads through a read-only
            # connection, and its SQL is built only from names the database itself lists.
            fig_row(list(
                uiOutput("db_picker"),
                numericInput("db_limit", "Rows to show:", min = 100, max = 10000,
                             step = 100, value = 1000),
                downloadButton("db_csv", "Download these rows"),
                p(class = "small text-muted",
                  "Every table and view the pipeline published, read as it is. The download
                  carries the rows in view, up to the limit above.")
            ), title = "The database",
                card(card_header("About this table"),
                     card_body(uiOutput("db_about")),
                     full_screen = TRUE),
                card(card_header("Rows"),
                     card_body(DT::DTOutput("db_grid"), min_height = "300px"),
                     card_footer(p(class = "small text-muted",
                                   "The table up to the limit, in the database's own order. The
                                   search box filters what is fetched.")),
                     full_screen = TRUE),
                card(card_header("Column dictionary"),
                     card_body(DT::DTOutput("db_dict"), min_height = "250px"),
                     card_footer(p(class = "small text-muted",
                                   "Every column as the database holds it, with the pipeline's own
                                   description where it publishes one."))),
            )
        ),
    )

)

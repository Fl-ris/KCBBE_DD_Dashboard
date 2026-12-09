library(shiny)
library(bslib)
library(plotly)


# ---- The two blocks every figure on this dashboard is built from ---------------------------
# ui.R is read before server.R loads inst/utils.R, so anything the interface needs is defined
# here rather than there - the same reason the input choices below repeat what utils.R documents.

#' A figure in a card with bslib's own full-screen button: the plot fills the card, so pressing
#' Expand redraws it at the size of the window (Close or Esc puts it back) and no second copy of
#' the figure has to be kept in sync. The figure's height goes to the card body as a minimum and
#' not to the plot as a fixed pixel height: in normal view the card is then header + figure + note,
#' in full screen the body grows with the window and the figure with it, and a screen too short
#' for a tall figure scrolls it instead of squashing it into a strip.
fig_card <- function(title, id, plot_height, kind = c("plot", "plotly"), footer = NULL, ...) {
    kind <- match.arg(kind)
    out <- if (identical(kind, "plotly")) plotlyOutput else plotOutput
    card(card_header(title),
         card_body(out(id, height = "100%"), ..., min_height = plot_height),
         if (!is.null(footer)) card_footer(footer),
         full_screen = TRUE)
}

#' A figure with its own control rail beside it. One long sidebar at the top of a tab is no use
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
        #tx_taxa table.dataTable, #da_table table.dataTable {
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

    "))),
    headerPanel("Dubbele Dijk Datadashboard"),
    navset_tab(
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
                                                 selectInput("qc_amp", "Amplicon:",
                                                             c("both amplicons" = "both",
                                                               "16S (bacteria)" = "16S",
                                                               "ITS (fungi)" = "ITS")),
                                                 selectInput("qc_arm", "Farming practice:",
                                                             c("both arms" = "", "conventional",
                                                               "regenerative", "2024 baseline")),
                                                 # the empty value is what qc_rows() reads as "no date filter";
                                                 # server.R fills the list from the table, per marker
                                                 selectInput("qc_date", "Sampling date:",
                                                             c("all dates" = "")),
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
                    "How many reads are left after each stage of preparing the data, added up over the libraries shown. Before the reads are cleaned they come in pairs, after it as single reads, so the bars are a sequence of counts and not one running total. The ITSxpress trim cuts the fungal marker out of a read and exists for ITS only, so a 16S bar that simply repeats the bar before it marks a stage that does not apply - nothing was lost there. The last bar is the rarefied depth: the number every diversity figure works from.")),

                                             fig_card("Sequencing depth per library", "qc_depth",
                                                      "460px",
                                                      footer = p(class = "small text-muted",
                    "Bars: how many read pairs each library started with. Black outline: how many were left after the reads had been denoised and filtered, so the gap between a bar top and its outline is what that cleaning cost. Both panels keep the same library order, because one library id is one plot core that was read on both amplicons - which is how a core that worked well on one marker and badly on the other becomes visible. A library that falls under the dashed line cannot be rarefied to the shared depth and is left out of the diversity figures. Grey bars are the 2024 baseline libraries, which belong to neither farming arm. The ITS libraries span four orders of magnitude, which is what the logarithmic switch is for.")),

                                             fig_card("Yield per stage", "qc_yield", "400px",
                                                      footer = p(class = "small text-muted",
                    "The share of its own input that a library kept at every stage of being prepared. DADA2, the step that turns raw reads into real sequences, keeps about half of them. The filter that throws out anything that is not fungus costs the bacterial amplicon almost nothing and the fungal one a great deal, because it removes the plant and other reads that the earlier trim could not reach. A stage missing from the 16S panel is one that does not exist for that amplicon, not one that failed.")),

                                             fig_card("Failed libraries and the shared depth",
                                                      "qc_failed", "400px",
                                                      footer = p(class = "small text-muted",
                    "A library left with fewer reads than the shared depth cannot supply the subsample every library is drawn from, so it is excluded and carries no diversity numbers at all. Everything kept is then rarefied down to the depth of the thinnest library kept - so one very shallow library makes every other library shallower as well. Both amplicons are drawn even when only one of them has exclusions, so the legend always shows what is what. Switch to hiding the excluded libraries to see the depth of what remains: that is what every other part of the dashboard works from.")),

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

                        # Every card here reads the published ASV table through phyloseq, so each
                        # carries its own amplicon (and, for the diversity card, its own metric)
                        # beside it: the tree of one marker and the heatmap of the other are a
                        # comparison a reader makes by looking at two cards at once.
                        fig_row(list(
                            selectInput("cmt_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS"))
                        ), fig_card("Phylogeny of the most abundant ASVs", "community_tree",
                                    "640px")),

                        fig_row(list(
                            selectInput("cmb_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS"))
                        ), fig_card("Composition per library", "community_bar", "540px")),

                        fig_row(list(
                            selectInput("cmo_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS"))
                        ), fig_card("Ordination of the libraries", "community_ord", "520px")),

                        fig_row(list(
                            selectInput("cmh_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS"))
                        ), fig_card("Most abundant ASVs per library", "community_heat", "760px")),

                        fig_row(list(
                            selectInput("cma_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            selectInput("cma_metric", "Diversity metric:",
                                        c("Shannon", "Evenness", "Observed features",
                                          "Faith's PD"))
                        ), fig_card("Alpha diversity per library", "community_alpha", "460px"))
                    ),

                    tabPanel("Alpha diversity",

                        # The dashboard's copy of pipeline/10_alpha.R. The pipeline draws one PNG per
                        # amplicon, grouping variable and rarefaction grouping; here each figure has
                        # its own rail, so the whole figure family fits on one tab and the controls
                        # stay beside the plot they belong to. Notes go under the plots, not in them:
                        # a ggplot subtitle is one line and is cut off at the edge of a narrow card.
                        fig_row(list(
                            selectInput("alb_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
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
                            # "" is what utils.R reads as "no date filter"; server.R fills the list
                            selectInput("alb_date", "Sampling date:", c("all dates" = "")),
                            checkboxInput("alb_points", "Show the individual libraries", TRUE)
                        ), fig_card("Alpha diversity per group", "al_box", "640px",
                                    footer = uiOutput("al_box_note"))),

                        fig_row(list(
                            selectInput("alc_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            checkboxGroupInput("alc_metrics", "Diversity metrics:",
                                               c("Shannon", "Evenness", "Observed features",
                                                 "Faith's PD"),
                                               selected = c("Shannon", "Evenness",
                                                            "Observed features", "Faith's PD")),
                            selectInput("alc_date", "Sampling date:", c("all dates" = ""))
                        ), fig_card("Mean with a 95% interval, per date and farming arm", "al_ci",
                                    "560px",
                                    footer = p(class = "small text-muted",
                    "The same libraries as the panels beside them, shown as a mean with a 95% interval instead of a box. Each point is one date in one farming arm, which is the comparison the farming question is actually made on - so picking a date in this rail narrows these points to that one, while the box plots keep both. The n beside a point says how many libraries its mean rests on."))),

                        fig_row(list(
                            selectInput("alh_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS"))
                        ), card(
                            card_header("Every alpha test published for this data",
                                        downloadButton("al_tests_csv", "Download the tests (CSV)")),
                            # fillable = FALSE: a plot and a table under it stack at their own
                            # heights instead of fighting over the card
                            card_body(plotOutput("al_heat", height = "420px"),
                                      DT::DTOutput("al_tests"), fillable = FALSE),
                            card_footer(p(class = "small text-muted",
                    "Each square answers one question: do these groups differ on this metric? Green means no clear difference was found, red means a clear one was, and the number in the square - the p-value - says how sure that is. So the deep green in a column is not a statement about colour or about sampling: it is a scale of certainty only. The table underneath lists the same tests with the number of libraries behind each one, the size of the difference and a note on what the p-value is worth.")),
                            full_screen = TRUE
                        )),

                        fig_row(list(
                            selectInput("alr_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            checkboxGroupInput("alr_metrics", "Diversity metrics:",
                                               c("Shannon", "Evenness", "Observed features",
                                                 "Faith's PD"),
                                               selected = c("Shannon", "Evenness",
                                                            "Observed features")),
                            selectInput("alr_group", "Group the curves by:",
                                        c("sampling date" = "sampling_date",
                                          "farming arm" = "farming_practices")),
                            checkboxInput("alr_band", "Band: +/- 1 SD over the iterations", TRUE),
                            selectInput("alr_date", "Sampling date:", c("all dates" = ""))
                        ), fig_card("Rarefaction curves: how complete the picture is", "al_rare",
                                    "640px",
                                    footer = p(class = "small text-muted",
                    "How complete the picture is at a given depth. Each line is built by taking repeated subsamples of growing size from the libraries of a group and measuring every subsample; the shaded band is the usual spread of those values. Read the shape and not the height: a line that is still rising where the dashed line stands means that metric still counts how deeply the libraries were read as much as how varied the soil is, so richness comparisons at that depth come with a caveat. Faith's PD exists for 16S only, because the ITS tree published here covers too few ASVs to measure a branch length over."))),

                        fig_row(list(
                            selectInput("als_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            selectInput("als_date", "Sampling date:", c("all dates" = ""))
                        ), fig_card("Richness against Shannon", "al_scatter", "620px",
                                    footer = p(class = "small text-muted",
                    "One dot per library, grouped by the crop that grew there, because the crop decides how much of a sample falls to a handful of dominant ASVs. Inside a panel the two metrics lie close to a single line: for these libraries observed features (how many kinds) and Shannon (how evenly they are spread) are very nearly the same measurement, so a difference found in one is not separate evidence in the other. Seven of the eight crop groups were sampled on one date only, so a crop here is mostly also a date. The dashed lines only follow the dots of their own panel and carry no uncertainty band."))),

                        fig_row(list(
                            selectInput("alx_date", "Sampling date:", c("all dates" = ""))
                        ), fig_card("Bacterial and fungal diversity side by side", "al_cross",
                                    "420px",
                                    footer = p(class = "small text-muted",
                    "Shannon of the 16S and ITS libraries of the same farming arms. Each panel is one amplicon and holds one box per farming arm beside the others, and both panels share one Shannon scale. This is the one figure that always shows both amplicons together, because its whole point is the gap between them - filtering to a single amplicon would remove it. Do not compare that gap with a difference between arms: the two markers were read, filtered and truncated differently, so their levels differ for technical reasons. What does carry over from one to the other is the shape of the spread within an amplicon.")))
                    ),

                    tabPanel("Species overview",

                        fig_row(list(
                            selectInput("tsk_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            selectInput("tsk_arm", "Farming practice:",
                                        c("both arms" = "", "conventional", "regenerative")),
                            sliderInput("tsk_top", "Top taxa:", 5, 60, 25, step = 5)
                        ), fig_card("Taxonomy flows, % of the reads of the selection", "tax_sankey",
                                    "720px", kind = "plotly")),

                        fig_row(list(
                            selectInput("tpi_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            selectInput("tpi_sample", "Library:", "all"),
                            sliderInput("tpi_top", "Top taxa:", 5, 60, 25, step = 5)
                        ), fig_card("Composition of one library", "tax_pie", "460px",
                                    kind = "plotly"))
                    ),

                    tabPanel("Taxonomy",

                        # The dashboard's copy of pipeline/30_taxonomy.R. The pipeline draws one PNG
                        # per amplicon and rank; every card here carries its own rank, its own number
                        # of named taxa and, where it applies, its own arm and date - so a reader can
                        # put the composition of the regenerative arm next to the heatmap of the same
                        # libraries without hunting for a menu at the top of the tab. Not every card
                        # can be filtered: the pooled, prevalence and resolution tables are published
                        # once per amplicon, and their rails say so, because a filter that moves
                        # nothing is worse than no filter.
                        fig_row(list(
                            selectInput("txst_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            selectInput("txst_rank", "Taxonomic rank:",
                                        c("genus", "family", "order", "class", "phylum")),
                            sliderInput("txst_top", "Taxa kept by name:", 5, 40, 12, step = 1),
                            selectInput("txst_arm", "Farming practice:",
                                        c("both arms" = "", "conventional", "regenerative",
                                          "2024 baseline")),
                            selectInput("txst_date", "Sampling date:", c("all dates" = ""))
                        ), fig_card("Composition per library", "tx_stack", "900px",
                                    footer = uiOutput("tx_stack_note"))),

                        fig_row(list(
                            selectInput("txhe_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            selectInput("txhe_rank", "Taxonomic rank:",
                                        c("genus", "family", "order", "class", "phylum")),
                            sliderInput("txhe_top", "Taxa as rows:", 5, 50, 30, step = 5),
                            selectInput("txhe_arm", "Farming practice:",
                                        c("both arms" = "", "conventional", "regenerative",
                                          "2024 baseline")),
                            selectInput("txhe_date", "Sampling date:", c("all dates" = ""))
                        ), fig_card("The most abundant taxa over the libraries", "tx_heat", "820px",
                                    footer = p(class = "small text-muted",
                    "One tile is the read share of one taxon in one library, on a logarithmic colour ramp - so a pale tile is a small share and not nothing, and a blank tile is a taxon with no read at all in that library, which says something about that library's depth rather than about the soil. The libraries keep the field's own order and each strip holds one farming arm, so a vertical band that runs straight through every library is a taxon that does not care how the field is farmed."))),

                        fig_row(list(
                            selectInput("txpr_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            selectInput("txpr_rank", "Taxonomic rank:",
                                        c("genus", "family", "order", "class", "phylum")),
                            sliderInput("txpr_label", "Taxa labelled:", 0, 25, 12, step = 1)
                        ), fig_card("How common is each taxon?", "tx_prev", "540px",
                                    footer = p(class = "small text-muted",
                    "Detection frequency against mean relative abundance for every taxon of this amplicon, the most abundant labelled. Taxa that are present in nearly every library but rarely abundant drive most composition tests, because a change in something that is everywhere is a change in the community; the ones in the upper right are the ones a dashboard should show first. Marker size is total reads and is never a farming arm. The whole published table is drawn, so no filter applies here either."))),

                        fig_row(list(
                            selectInput("txri_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                            selectInput("txri_date", "Sampling date:", c("all dates" = ""))
                        ), fig_card("Genus richness per library", "tx_richness", "460px",
                                    footer = p(class = "small text-muted",
                    "How many genera had at least one read in a library, by arm and sampling date. It is counted before the libraries were rarefied to one shared depth, so a deeper-sequenced library sees more genera: read the rarefied observed features on the alpha diversity tab before reading a richness difference out of this figure. Grey is the 2024 baseline, which belongs to neither farming arm."))),

                        fig_row(list(
                            selectInput("txsp_amp", "Amplicon:",
                                        c("ITS (fungi)" = "ITS", "16S (bacteria)" = "16S"))
                        ), fig_card("The most abundant fungal species", "tx_species", "620px",
                                    footer = p(class = "small text-muted",
                    "Species-level read counts for the fungal marker only: the bacterial reference names no taxon below genus. A name with an (indet.) suffix is a UNITE placeholder, and 'sp' and 'Incertae sedis' names count as unresolved, so most fungal lineages stop at genus or at an unnamed hypothesis - a species bar here is a claim about a sequence, not about a known fungus. Bar colours are families; a grey bar is a species UNITE gives no family for."))),

                        fig_row(list(
                            p(class = "small text-muted",
                              "No filters: this figure compares the two markers, so both amplicons
                               are always drawn.")
                        ), fig_card("How deep does the taxonomy get resolved?", "tx_resolution",
                                    "460px",
                                    footer = p(class = "small text-muted",
                    "How many taxa carry a label at each rank, coloured by the deepest rank that lineage actually reaches - the colours say nothing about farming and are not the arm colours. Both markers are always drawn, because the comparison between them is the point: much of the fungal material resolves only to family, order or an unnamed UNITE hypothesis, which is why the composition figures are read at genus or family and not at species."))),

                        fig_row(list(
                            selectInput("txta_amp", "Amplicon:",
                                        c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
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

                        # The dashboard's copy of pipeline/40_da.R. The farming contrast is one model
                        # run twice - once on independent plot x date units, once on libraries - and
                        # the genera that clear the bar differ between the two, so the counting unit
                        # is a choice a reader makes next to each figure. 16S has no genus at adjusted
                        # p < 0.05 in this run, and the cards that would draw an empty figure say so.
                        fig_row(list(
                            selectInput("davo_amp", "Amplicon:",
                                        c("ITS (fungi)" = "ITS", "16S (bacteria)" = "16S")),
                            selectInput("davo_unit", "Counting unit:",
                                        c("plot x date units (independent)" = "unit",
                                          "libraries (both cores counted)" = "sample")),
                            sliderInput("davo_label", "Genera labelled:", 0, 15, 8, step = 1)
                        ), fig_card("DESeq2 volcano: effect against evidence", "da_volcano",
                                    "560px",
                                    footer = p(class = "small text-muted",
                    "Each point is one genus. The horizontal position is the apeglm-shrunk log2 fold change, which is the size to report, and the height is the evidence against there being no difference at all. The grey tick beside a point is the unshrunk estimate - the number the p-value is actually computed from - drawn only where the two differ by more than 0.05 log2. Shrinkage is adaptive: a genus the data can resolve keeps its change, a genus they cannot is pulled towards zero. Only the smallest adjusted p-values are labelled. Vermillion means flagged and is never a farming arm, and where no genus clears the bar every point is drawn in one grey, because there is no flag left to show."))),

                        fig_row(list(
                            selectInput("dama_amp", "Amplicon:",
                                        c("ITS (fungi)" = "ITS", "16S (bacteria)" = "16S")),
                            selectInput("dama_unit", "Counting unit:",
                                        c("plot x date units (independent)" = "unit",
                                          "libraries (both cores counted)" = "sample"))
                        ), fig_card("Fold change against abundance", "da_ma", "480px",
                                    footer = p(class = "small text-muted",
                    "The same genera against how abundant they were. Genera below the abundance filter of the model were dropped before testing, which is what keeps the low-count fan out of the significant list, and the table at the bottom of this tab names the filter each dropped genus fell to. The shrunk estimate is deliberately tight at low counts: a genus seen in two units cannot be resolved, and its unshrunk value is the tick in the volcano."))),

                        fig_row(list(
                            selectInput("daba_amp", "Amplicon:",
                                        c("ITS (fungi)" = "ITS", "16S (bacteria)" = "16S")),
                            selectInput("daba_unit", "Counting unit:",
                                        c("plot x date units (independent)" = "unit",
                                          "libraries (both cores counted)" = "sample"))
                        ), fig_card("Which genera respond to the farming practice", "da_bar",
                                    "520px",
                                    footer = p(class = "small text-muted",
                    "The genera that cleared adjusted p < 0.05, with the model holding sampling date and block fixed. The bar is the shrunk effect. The open ring and its whisker are the unshrunk estimate and its 95% interval, drawn around the ring on purpose: the standard error published with the row belongs to the unshrunk estimate, so an interval around a shrunk bar would be an interval around nothing. The thin grey line between ring and bar end is what shrinkage took off. A whisker that crosses zero while the bar does not means the two estimators disagree and the genus is indicative only. Where the whole set has been shrunk to about zero, the marks show the unshrunk values instead and the spread in the picture is shrinkage doing its work. Colour is the arm the genus is higher in. Check the volcano before quoting a genus."))),

                        fig_row(list(
                            selectInput("daam_amp", "Amplicon:",
                                        c("ITS (fungi)" = "ITS", "16S (bacteria)" = "16S")),
                            selectInput("daam_unit", "Counting unit:",
                                        c("plot x date units (independent)" = "unit",
                                          "libraries (both cores counted)" = "sample"))
                        ), fig_card("The counts those fold changes come from", "da_armmeans",
                                    "560px",
                                    footer = p(class = "small text-muted",
                    "Mean normalised counts of the same genera in each arm. Read the size of the bar before the size of the ratio: a genus present in one unit only will show a large fold change on a small count. The two panels keep their own axis scales, so bars of equal height in the two panels are not equal counts. The 2024 baseline is not part of this comparison, because it has no farming arm."))),

                        fig_row(list(
                            selectInput("daut_amp", "Amplicon:",
                                        c("ITS (fungi)" = "ITS", "16S (bacteria)" = "16S"))
                        ), fig_card("The two counting units compared", "da_unit_vs_sample",
                                    "520px",
                                    footer = p(class = "small text-muted",
                    "The same model run twice, on independent plot x date units and on libraries. They usually agree on size and direction; the library-level run reaches significance more often because the two cores of one plot are then counted twice, which is why the unit-level column is the headline of this database. Where no genus is significant at unit level the points are drawn in one grey and the figure shows only how closely the two units track each other."))),
                    
                        fig_row(list(
                            selectInput("dain_amp", "Amplicon:",
                                        c("ITS (fungi)" = "ITS", "16S (bacteria)" = "16S")),
                            sliderInput("dain_top", "Bars per arm:", 2, 10, 6, step = 1)
                        ), fig_card("Genera faithful to one farming arm", "da_indicators",
                                    "700px",
                                    footer = p(class = "small text-muted",
                    "IndVal.g per genus, coloured by the arm it indicates. The value is high only when a genus is both comparatively abundant in that arm and found in most of that arm's plot x date units, so it is a different claim from a fold change - and it survives when no fold change clears the multiple-testing threshold. The two panels permute the practice labels differently, within a sampling date and within a block, which is the difference between 'this genus separates the arms however you slice the trial' and 'it separates them inside a block, where date and place are held'. The p-values stand next to the bars because with a handful of units the resolution floor is part of the reading: a p at the floor means the genus beat every arrangement the restriction allows, and a p just above it may mean only that the trial is small. A shorter bar list is the slider in this rail, not an arm without indicators."))),

                        fig_row(list(
                            selectInput("dat_amp", "Amplicon:",
                                        c("ITS (fungi)" = "ITS", "16S (bacteria)" = "16S")),
                            selectInput("dat_unit", "Counting unit:",
                                        c("plot x date units (independent)" = "unit",
                                          "libraries (both cores counted)" = "sample"))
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
                selectInput("cor_amp", "Amplicon:",
                            c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                selectInput("cor_test", "Test:",
                            c("PERMANOVA (location)" = "PERMANOVA",
                              "PERMDISP (spread)" = "PERMDISP"))
            ), fig_card("Which factor shifts the community?", "cor_heat", "480px",
                        kind = "plotly",
                        footer = p(class = "small text-muted",
                "Each cell is one p-value for that factor at that distance: a low (red) p means the communities of the groups sit apart, a high (green) one means no difference was found. Hover for the test statistic and n, and switch to PERMDISP to check whether a low PERMANOVA p is a shift in location or only a difference in spread."))),

            fig_row(list(
                selectInput("corp_amp", "Amplicon:",
                            c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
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
                "Each bar is the share of the community (adjusted R2) that one factor explains while the other factors of the model are held in, with its permutation p on the bar. Soil communities rarely explain more than a few percent, so compare the bars with each other rather than with 1.")))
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
                        "Mean share of each group over the libraries of an arm; the rest folds into 'other'. Compare the arms with each other, not with 1."))),

            fig_row(list(
                selectInput("fams_norm", "Shares of:",
                            c("labelled reads" = "labelled", "all filtered reads" = "filtered")),
                sliderInput("fams_top", "Groups drawn as themselves:", 5, 20, 10),
                # choices filled by the server from the published table, arm- and date-labelled
                selectInput("fams_ids", "Libraries:", choices = NULL, multiple = TRUE)
            ), fig_card("Functional groups per library", "fa_samples", "560px",
                        footer = p(class = "small text-muted",
                        "One stacked bar per library, faceted by arm and kept in field order. With nothing selected all 48 libraries are drawn."))),

            fig_row(list(
                # choices filled by the server: the most abundant groups, top five preselected
                selectInput("fag_groups", "Groups:", choices = NULL, multiple = TRUE),
                selectInput("fag_norm", "Shares of:",
                            c("labelled reads" = "labelled", "all filtered reads" = "filtered"))
            ), fig_card("Group shares per library, by arm", "fa_groups", "440px",
                        footer = p(class = "small text-muted",
                        "Each panel is one FAPROTAX group: boxes span the libraries of an arm, dots are individual libraries. This draws the published table; it is not a test."))),

            fig_row(list(),
                     fig_card("How certain are the labels?", "fa_coverage", "440px",
                              footer = p(class = "small text-muted",
                              "FAPROTAX 2 labels every OTU, so coverage is 100% everywhere; this card shows instead the share of each library's filtered reads whose OTU carries no function with a confident probability (best p < 0.9). A high share makes every share above a share resting on uncertain inference.")),
                     card(card_header("Confidence per library"),
                          DT::DTOutput("fa_cov_table")))),

                nav_panel("PICRUSt2 predictions",

            # PICRUSt2 predicts functional abundances from the 16S markers themselves (step 12 of
            # the dataset pipeline); the app reads what the KCBBE_Datadashboard pipeline publishes
            # (out/picrust2_abundance.csv, out/picrust2_summary.csv, out/da_functional.csv) and
            # never reruns the prediction. The published rows come from the strat16 pilot - a
            # 16S-only subset of the full run - until the full run has step 12 too.
            card(card_header("Reading this tab"),
                 p(class = "small text-muted",
                   "PICRUSt2 places the 16S ASVs on the reference tree and reads the functional",
                   "content of their relatives: KEGG orthologues (KO), EC numbers and pathway",
                   "abundances are predicted, not measured. The published predictions below come",
                   "from the stratified 16S pilot (strat16: 16 of the field's libraries, 16S only);",
                   "the full run will carry its own predictions once its step 12 has run, and this",
                   "tab will follow the published table without changing.")),

            fig_row(list(
                selectInput("pic_marker", "Predicted by:",
                            c("KEGG orthologues (KO)" = "ko",
                              "EC numbers" = "ec", "Pathways" = "pathway")),
                sliderInput("pic_top", "Markers drawn as themselves:", 5, 30, 10)
            ), fig_card("Predicted function per library", "pic_stack", "560px",
                        footer = p(class = "small text-muted",
                        "One stacked bar per pilot library, faceted by farming arm and kept in field order: the share of that library's predicted abundance carried by each marker, the rest folded into 'other'. Markers are identifiers (K02588, EC:1.14.99.-, PWY-...); the nitrogen card below names the ones that matter here."))),

            fig_row(list(
                selectInput("pic_arm_marker", "Predicted by:",
                            c("KEGG orthologues (KO)" = "ko",
                              "EC numbers" = "ec", "Pathways" = "pathway")),
                sliderInput("pic_arm_top", "Markers drawn as themselves:", 5, 30, 10)
            ), fig_card("Predicted function per farming practice", "pic_arm", "440px",
                        footer = p(class = "small text-muted",
                        "Mean share of each marker over the libraries of an arm. With 16 pilot libraries the arms are small; compare the arms with each other, not with 1."))),

            fig_row(list(),
                     fig_card("How much of the prediction is trustworthy?", "pic_nsti", "440px",
                              footer = p(class = "small text-muted",
                              "NSTI scores how well each ASV's placement on the reference tree matches the tree's own expectation; above 2.0 the prediction is noise and step 12 dropped those ASVs. The bar shows each pilot library's read-weighted NSTI against that cut-off - everything under it, so the predictions rest on well-placed markers.")),
                     card(card_header("Step-12 summary"),
                          DT::DTOutput("pic_sum_table"))),

            card(card_header("Nitrogen-cycle differential abundance (pilot)"),
                 card_body(
                     selectInput("pic_da_term", "Contrast:",
                                 c("Farming (regenerative vs conventional)" = "farming_practices",
                                   "Sampling date" = "sampling_date")),
                     DT::DTOutput("pic_da_table"), min_height = "300px"),
                 card_footer(p(class = "small text-muted",
                 "ANCOM-BC2 over the predicted nitrogen-cycle KO abundances (step 12b): one row per KO, regenerative vs conventional, with the gene and process from the KO table. The pilot tested 20 KOs on 14 libraries and found none significant at q < 0.05 - this table is that null result, with the effect sizes and intervals, not a showcase.")),
                 full_screen = TRUE),
                )
            )
        ),

        nav_panel("Browse database", "Database stuff here..."),
    )

)

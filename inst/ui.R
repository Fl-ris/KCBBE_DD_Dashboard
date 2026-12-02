library(shiny)
library(bslib)
library(plotly)


ui <- page_fluid(
    # Bootstrap gives every .table width:100%, which squeezes the QC tables into the card: a library
    # id breaks over three lines and a row becomes a paragraph. Those two tables carry one text
    # column each and are meant to scroll sideways instead, so they keep their natural width here.
    tags$head(tags$style(HTML("
        #qc_steps table.dataTable, #qc_flags table.dataTable, #al_tests table.dataTable {
            width: max-content !important;
            min-width: 100%;
        }
    "))),
    headerPanel("Dubbele Dijk Datadashboard"),
    navset_tab(
        nav_panel(
            "QC",

                # Quality control of how the data were produced, from pipeline/out/dashboard.sqlite.
                # The notes sit under the plots rather than in the plots: a ggplot caption cannot
                # wrap, so a long one is cut off at the right edge of a narrow card. The choices here
                # repeat what inst/utils.R documents for the QC functions - ui.R is read before utils.R.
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

                                             card(
                                                 card_header("Read flow, from import to the shared depth"),
                                                 plotOutput("qc_flow", height = "380px"),
                                                 card_footer(p(class = "small text-muted",
                    "How many reads are left after each stage of preparing the data, added up over the libraries shown. Before the reads are cleaned they come in pairs, after it as single reads, so the bars are a sequence of counts and not one running total. The ITSxpress trim cuts the fungal marker out of a read and exists for ITS only, so a 16S bar that simply repeats the bar before it marks a stage that does not apply - nothing was lost there. The last bar is the rarefied depth: the number every diversity figure works from."))
                                             ),

                                             card(
                                                 card_header("Sequencing depth per library"),
                                                 plotOutput("qc_depth", height = "460px"),
                                                 card_footer(p(class = "small text-muted",
                    "Bars: how many read pairs each library started with. Black outline: how many were left after the reads had been denoised and filtered, so the gap between a bar top and its outline is what that cleaning cost. Both panels keep the same library order, because one library id is one plot core that was read on both amplicons - which is how a core that worked well on one marker and badly on the other becomes visible. A library that falls under the dashed line cannot be rarefied to the shared depth and is left out of the diversity figures. Grey bars are the 2024 baseline libraries, which belong to neither farming arm. The ITS libraries span four orders of magnitude, which is what the logarithmic switch is for."))
                                             ),

                                             card(
                                                 card_header("Yield per stage"),
                                                 plotOutput("qc_yield", height = "400px"),
                                                 card_footer(p(class = "small text-muted",
                    "The share of its own input that a library kept at every stage of being prepared. DADA2, the step that turns raw reads into real sequences, keeps about half of them. The filter that throws out anything that is not fungus costs the bacterial amplicon almost nothing and the fungal one a great deal, because it removes the plant and other reads that the earlier trim could not reach. A stage missing from the 16S panel is one that does not exist for that amplicon, not one that failed."))
                                             ),

                                             card(
                                                 card_header("Failed libraries and the shared depth"),
                                                 plotOutput("qc_failed", height = "400px"),
                                                 card_footer(p(class = "small text-muted",
                    "A library left with fewer reads than the shared depth cannot supply the subsample every library is drawn from, so it is excluded and carries no diversity numbers at all. Everything kept is then rarefied down to the depth of the thinnest library kept - so one very shallow library makes every other library shallower as well. Both amplicons are drawn even when only one of them has exclusions, so the legend always shows what is what. Switch to hiding the excluded libraries to see the depth of what remains: that is what every other part of the dashboard works from."))
                                             ),

                                             card(
                                                 card_header("Laboratory QC of the DNA extracts"),
                                                 plotOutput("qc_nanodrop", height = "460px"),
                                                 card_footer(p(class = "small text-muted",
                    "Nanodrop readings of the gDNA extracts, which say how clean the extracted DNA is. One field sample provided two libraries but only one extract, so these points are extracts and not libraries. The readings of the PCR product that actually went into the sequencer are a different pair, and most libraries do not have a usable one - which is why purity is reported here but is never a reason to exclude a library. The green band and the dashed line come from the sliders above, so this panel and the list under it always grade on exactly the same numbers."))
                                             ),

                                             card(
                                                 card_header("QC log per stage"),
                                                 DT::DTOutput("qc_steps"),
                                                 card_footer(p(class = "small text-muted",
                    "What each stage of preparing the data reported about itself: reads in, reads out, the share kept, how many distinct sequences survived, and what the stage did. The stages are numbered in the order the data were processed; the early ones count read pairs and the later ones single reads, so those two columns are not one running total. Two stages move no reads at all: one is the decision about how short to truncate the reads, the other only names sequences without removing any. The differential-abundance stage is a result rather than a quality check, so it lives under Statistics instead."))
                                             ),

                                             card(
                                                 card_header("Libraries and their QC flags",
                                                             downloadButton("qc_flags_csv",
                                                                            "Download the flags (CSV)")),
                                                 DT::DTOutput("qc_flags"),
                                                 card_footer(p(class = "small text-muted",
                    "Every library shown with the flags it carries, most serious first. An error is a library that was excluded; a warning is a library that was kept but should be read with care; info means a measurement is missing. The A260/280 band and the A260/230 line are the sliders above, so this list and the purity panel always move together. The two depth flags follow different rules and are not a ladder: the error is a library under the shared depth its amplicon is rarefied to, which is what leaves it without diversity numbers, and the warning is a library that was kept but sits under a quarter of the median depth of the libraries shown - its own read count is atypical, and when it is the thinnest in view, the shared depth every library is drawn from comes out of it. That median is the one of the libraries currently in view, so filtering this tab narrows the yardstick."))
                                             )
                ),
        ),
        nav_panel("Information", "..."),
        nav_panel(
            "Statistics",

                tabsetPanel(
                    tabPanel("Phyloseq",


                page_sidebar(title = "Phyloseq plots:",
                                             sidebar=(list(
                                                 selectInput("alpha_amp", "Amplicon:",
                                                             c("16S (bacteria)" = "16S",
                                                               "ITS (fungi)" = "ITS")),
                                                 selectInput("alpha_metric", "Diversity metric:",
                                                             c("Shannon", "Evenness",
                                                               "Observed features", "Faith's PD"))
                                             )),

                                             card(
                                                 card_header("Phylogeny of the most abundant ASVs"),
                                                 plotOutput("community_tree", height = "640px")),
                                             card(
                                                 card_header("Composition per library"),
                                                 plotOutput("community_bar", height = "540px")),
                                             card(
                                                 card_header("Ordination of the libraries"),
                                                 plotOutput("community_ord", height = "520px")),
                                             card(
                                                 card_header("Most abundant ASVs per library"),
                                                 plotOutput("community_heat", height = "760px")),
                                             card(
                                                 card_header("Alpha diversity per library"),
                                                 plotOutput("community_alpha", height = "460px"))
                                )), tabPanel("Alpha diversity",

                # The dashboard's copy of pipeline/10_alpha.R. The pipeline draws one PNG per
                # amplicon, grouping variable and rarefaction grouping; here the reader picks those,
                # so the whole figure family fits on one tab. Notes go under the plots, not in them:
                # a ggplot subtitle is one line and is cut off at the edge of a narrow card.
                page_sidebar(title = "Within-library diversity:",
                                             sidebar=(list(
                                                 selectInput("al_amp", "Amplicon:",
                                                             c("16S (bacteria)" = "16S",
                                                               "ITS (fungi)" = "ITS")),
                                                 # ITS carries no Faith's PD, so that panel simply does not
                                                 # appear for it
                                                 checkboxGroupInput("al_metrics", "Diversity metrics:",
                                                                    c("Shannon", "Evenness",
                                                                      "Observed features", "Faith's PD"),
                                                                    selected = c("Shannon", "Evenness",
                                                                                 "Observed features",
                                                                                 "Faith's PD")),
                                                 selectInput("al_group", "Group the libraries by:",
                                                             c("farming practice" = "farming_practices",
                                                               "sampling date" = "sampling_date",
                                                               "covered crop" = "covered_crop",
                                                               "block" = "block")),
                                                 # "" is what utils.R reads as "no date filter"; server.R
                                                 # fills the list, per amplicon
                                                 selectInput("al_date", "Sampling date:",
                                                             c("all dates" = "")),
                                                 checkboxInput("al_points", "Show the individual libraries",
                                                               TRUE),
                                                 selectInput("al_rare_group", "Rarefaction curves by:",
                                                             c("sampling date" = "sampling_date",
                                                               "farming arm" = "farming_practices")),
                                                 checkboxInput("al_rare_band",
                                                               "Rarefaction band: +/- 1 SD over the iterations",
                                                               TRUE)
                                             )),

                                             card(
                                                 card_header("Alpha diversity per group"),
                                                 plotOutput("al_box", height = "640px"),
                                                 uiOutput("al_box_note")
                                             ),

                                             card(
                                                 card_header("Mean with a 95% interval, per date and farming arm"),
                                                 plotOutput("al_ci", height = "560px"),
                                                 card_footer(p(class = "small text-muted",
                    "The same libraries as the panels above, shown as a mean with a 95% interval instead of a box. Each point is one date in one farming arm, which is the comparison the farming question is actually made on - so picking a date in the menu narrows these points to that one, while the panels above keep both. The n beside a point says how many libraries its mean rests on."))
                                             ),

                                             card(
                                                 card_header("Every alpha test published for this data",
                                                             downloadButton("al_tests_csv",
                                                                            "Download the tests (CSV)")),
                                                 plotOutput("al_heat", height = "420px"),
                                                 DT::DTOutput("al_tests"),
                                                 card_footer(p(class = "small text-muted",
                    "Each square answers one question: do these groups differ on this metric? Green means no clear difference was found, red means a clear one was, and the number in the square - the p-value - says how sure that is. So the deep green in a column is not a statement about colour or about sampling: it is a scale of certainty only. The table underneath lists the same tests with the number of libraries behind each one, the size of the difference and a note on what the p-value is worth."))
                                             ),

                                             card(
                                                 card_header("Rarefaction curves: how complete the picture is"),
                                                 plotOutput("al_rare", height = "640px"),
                                                 card_footer(p(class = "small text-muted",
                    "How complete the picture is at a given depth. Each line is built by taking repeated subsamples of growing size from the libraries of a group and measuring every subsample; the shaded band is the usual spread of those values. Read the shape and not the height: a line that is still rising where the dashed line stands means that metric still counts how deeply the libraries were read as much as how varied the soil is, so richness comparisons at that depth come with a caveat. Faith's PD exists for 16S only, because the ITS tree published here covers too few ASVs to measure a branch length over."))
                                             ),

                                             card(
                                                 card_header("Richness against Shannon"),
                                                 plotOutput("al_scatter", height = "620px"),
                                                 card_footer(p(class = "small text-muted",
                    "One dot per library, grouped by the crop that grew there, because the crop decides how much of a sample falls to a handful of dominant ASVs. Inside a panel the two metrics lie close to a single line: for these libraries observed features (how many kinds) and Shannon (how evenly they are spread) are very nearly the same measurement, so a difference found in one is not separate evidence in the other. Seven of the eight crop groups were sampled on one date only, so a crop here is mostly also a date. The dashed lines only follow the dots of their own panel and carry no uncertainty band."))
                                             ),

                                             card(
                                                 card_header("Bacterial and fungal diversity side by side"),
                                                 plotOutput("al_cross", height = "420px"),
                                                 card_footer(p(class = "small text-muted",
                    "Shannon of the 16S and ITS libraries of the same farming arms. Each panel is one amplicon and holds one box per farming arm beside the others, and both panels share one Shannon scale. This is the one figure that always shows both amplicons together, because its whole point is the gap between them - filtering to a single amplicon would remove it. Do not compare that gap with a difference between arms: the two markers were read, filtered and truncated differently, so their levels differ for technical reasons. What does carry over from one to the other is the shape of the spread within an amplicon."))
                                             )
                                )), tabPanel("Species overview",

                page_sidebar(title = "Species overview:",
                                             sidebar=(list(
                                                 selectInput("tax_amp", "Amplicon:",
                                                             c("16S (bacteria)" = "16S",
                                                               "ITS (fungi)" = "ITS")),
                                                 selectInput("tax_arm", "Farming practice:",
                                                             c("both arms" = "", "conventional", "regenerative")),
                                                 sliderInput("tax_top", "Top taxa:", 5, 60, 25, step = 5),
                                                 selectInput("tax_sample", "Pie chart of:", "all")
                                             )),

                                             card(
                                                 card_header("Taxonomy flows, % of the reads of the selection"),
                                                 plotlyOutput("tax_sankey", height = "720px")),
                                             card(
                                                 card_header("Composition of one library"),
                                                 plotlyOutput("tax_pie", height = "460px"))
                                )), tabPanel("Other graphs here...", "test."),
                ),



        ),
        nav_panel("Correlations", "Correlations between features here."),
        nav_menu(
            "References",
            "References:",
            nav_item(a(
                "Zotero", href = "https://www.zotero.org/groups/6709354/kcbbe_dubbele_dijken"
            )),
            "----",

            "The Github repository for this dashboard:",
            nav_item(a(
                "Shiny", href = "https://github.com/Fl-ris/KCBBE_Datadashboard"
            )),

        ),
        nav_panel("Browse database", "Database stuff here..."),
    ),

)

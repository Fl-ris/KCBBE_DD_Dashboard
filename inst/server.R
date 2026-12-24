#################################
# Dubbele Dijk datadashboard  ###
# Author: Floris Menninga     ###
# Version: 1                  ###
#################################

library(shiny)
library(tidyverse)
library(DT)
library(here)
library(plotly)

# utils.R sits next to this file, whether the app runs from the source tree or from the
# installed package.
utils_file <- system.file("utils.R", package = "kcbbedashboard")
utils_file <- if (nzchar(utils_file)) utils_file else "utils.R"

# The landing tab's module, read the same way (ui.R reads it too, for its half). It is sourced
# into this file's own environment unconditionally: Shiny also sources every .R file of the app
# directory into an environment of its own, and the module's closures must see the utils
# functions, which are copied into this scope below.
sel_file <- system.file("selection.R", package = "kcbbedashboard")
sel_file <- if (nzchar(sel_file)) sel_file else "selection.R"
source(sel_file, local = environment())

# source() evaluates without byte-compiling, and the helpers below run on every figure of every
# session. Compile them once per R process into a cached environment and copy the result into
# this scope; the cache is keyed on the file's modification time, so editing utils.R recompiles.
{
    utils_key <- paste(normalizePath(utils_file), file.info(utils_file)$mtime, sep = "|")
    ge <- globalenv()
    if (!identical(getOption("kcbbe.utils_key"), utils_key) ||
        !exists("kcbbe_utils_env", ge, inherits = FALSE)) {
        e <- new.env(parent = globalenv())
        source(utils_file, local = e)
        for (nm in ls(e)) {
            v <- get(nm, e)
            if (is.function(v)) v <- tryCatch(compiler::cmpfun(v), error = function(x) v)
            assign(nm, v, envir = e)
        }
        assign("kcbbe_utils_env", e, envir = ge)
        options(kcbbe.utils_key = utils_key)
    }
    e <- get("kcbbe_utils_env", ge)
    for (nm in ls(e)) assign(nm, get(nm, e))
}


server <- function(input, output, session) {

    # Every figure carries its own control rail beside it (inst/ui.R: fig_row), so the inputs of a
    # card are read by prefix rather than by name: inp("txst", "amp") is input$txst_amp. The
    # default is what a card shows before its rail has been bound on first paint, so no figure has
    # to repeat the default of every control it reads.
    inp <- function(prefix, key, default = NULL) {
        v <- input[[paste0(prefix, "_", key)]]
        if (is.null(v)) default else v
    }

    # The landing tab's sample-core selection. libs() is the rows of all_libs() at the marker the
    # amplicon switch picked; libs_all() carries every marker of the picked cores, for the
    # cross-marker figures; cores() are the picked ids alone, for the 16S-only published tables.
    cohort <- selection_server("sel")
    AMP <- function() cohort$amp()

    output$cohort_banner <- renderUI(
        p(class = "small text-muted",
          sprintf("In view: %s of %d sample cores - picked on the Choose libraries tab.",
                  amp_label(AMP()),
                  length(cohort$cores()))))

    # ---- Community plots (Statistics / Phyloseq) ----------------------------------------------
    # pipeline/empress/out (ASVs, taxonomy, phylogeny) and out/samples.
    output$community_tree <- renderPlot(tree_plot(AMP()))

    output$community_bar <- renderPlot(bar_plot(AMP(), cohort$libs()))

    output$community_ord <- renderPlot(ord_plot(AMP(), cohort$libs()))

    output$community_heat <- renderPlot(heat_plot(AMP(), cohort = cohort$libs()))

    output$community_alpha <- renderPlot(alpha_plot(AMP(), inp("cma", "metric", "Shannon"),
                                                    cohort$libs()))

    # ---- Species overview ---------------------------------------------------------------------
    # Sankey flows and one pie, from out/database.db and composition.csv, pooled over the cohort.
    output$tax_sankey <- renderPlotly({
        ids <- unique(cohort$libs()$sample_id)
        validate(need(length(ids) > 0, "No libraries match this selection."))
        sankey_plot(ids, AMP(), inp("tsk", "top", 25),
                    sprintf("%s \u00b7 %d libraries", AMP(), length(ids)))
    })

    output$tax_pie <- renderPlotly(pie_plot(AMP(), unique(cohort$libs()$sample_id),
                                            inp("tpi", "top", 25)))

    # ---- Correlations ------------------------------------------------------------------
    # The published PERMANOVA / PERMDISP grid and partition model, read from beta_tests and
    # beta_partition and drawn as-is: the app never refits a model.
    output$cor_heat <- renderPlotly({
        cor_heat(AMP(), inp("cor", "test", "PERMANOVA"))
    })

    output$cor_part <- renderPlotly({
        cor_part_plot(AMP(), inp("corp", "model", "core"), inp("corp", "sch", "within_block"))
    })

    # The soil scatter reads the two soil tables the pipeline publishes (R/inputs.R); when
    # they are not in the database it says so in the card instead of drawing nothing.
    output$soil_scatter <- renderPlotly({
        soil_scatter_plot(AMP(), inp("soil", "metric", "shannon"),
                          inp("soil", "var", "moisture_pct"))
    })

    # The soil screen reads the soil_correlations table the pipeline's analysis stage publishes
    # (R/analyses.R); like the scatter above it says so in the card when the table is absent.
    output$soil_corr_heat <- renderPlotly({
        soil_corr_heat(AMP(), inp("soilcorr", "stratum", "adjusted"))
    })

    output$soil_corr_table <- DT::renderDT({
        d <- soil_corr_pairs(AMP(), inp("soilcorr", "stratum", "adjusted"))
        shiny::validate(shiny::need(!is.null(d) && nrow(d),
            "No soil correlations are published for this amplicon and stratum."))
        DT::datatable(d, rownames = FALSE, selection = "none",
                      options = list(pageLength = 12, scrollX = TRUE, dom = "tip"))
    })

    # ---- QC tab -----------------------------------------------------------------------
    # The one tab that keeps a single shared set of controls: one filtered table of libraries
    # drives every figure, the numbers above them and the flag list, so no card on the tab can
    # disagree with another about what is in view. The rail is sticky in CSS for the same reason
    # the figures do not get their own: it belongs to all of them at once.
    qc_x <- reactive(qc_rows(AMP(), cohort$libs(),
                             keep_failed = identical(input$qc_drop, "keep")))

    output$qc_metrics <- renderUI({
        m <- qc_metrics(qc_x(), input$qc_band, input$qc_a230)
        do.call(bslib::layout_column_wrap,
                c(list(width = "12rem", gap = 0.4),
                  lapply(m, function(k)
                      card(class = "border p-2",
                           tags$small(class = "text-muted", k$label),
                           tags$h4(class = "mb-1", k$value),
                           tags$small(class = "text-muted", k$sub)))))
    })

    output$qc_flow <- renderPlot(flow_plot(qc_x()))

    output$qc_depth <- renderPlot(depth_plot(qc_x(), log_y = isTRUE(input$qc_log),
                                            sort = input$qc_sort))

    output$qc_yield <- renderPlot(yield_plot(qc_x()))

    output$qc_failed <- renderPlot(failed_plot(qc_x(), log_y = isTRUE(input$qc_log)))

    output$qc_nanodrop <- renderPlot(nanodrop_plot(qc_x(), input$qc_band, input$qc_a230))

    output$qc_steps <- DT::renderDT({
        p <- DT::datatable(step_log(AMP()), rownames = FALSE, selection = "none",
                           colnames = c("step", "amplicon", "reads are", "reads in", "reads out",
                                        "% kept", "ASVs in", "ASVs out", "what the step did"),
                           options = list(pageLength = 12, scrollX = TRUE, scrollY = "360px",
                                          dom = "tip", autoWidth = FALSE,
                           columnDefs = dt_widths(c(125, 75, 90, 105, 110, 70, 80, 85,
                                                                   470), right = 4:8)))
        p <- DT::formatRound(p, columns = c("reads_in", "reads_out", "asvs_in", "asvs_out"),
                             digits = 0, mark = ",")
        DT::formatRound(p, columns = "pct_reads_kept", digits = 1)
    })

    # Named apart from qc_flags(), which is the function it calls: assigning a reactive under the
    # function's own name would shadow it in this scope and turn the call into "non-function".
    qc_flag_tbl <- reactive(qc_flags(qc_x(), input$qc_band, input$qc_a230))

    output$qc_flags <- DT::renderDT({
        f <- qc_flag_tbl()
        if (identical(input$qc_sev, "flagged")) f <- f[severity != "passed"]
        if (identical(input$qc_sev, "error")) f <- f[severity == "error"]
        shiny::validate(shiny::need(
            nrow(f) > 0,
            if (identical(input$qc_sev, "error"))
                "No library in view is an error at these thresholds - switch back to showing all
                libraries to see the warnings it does carry."
            else if (identical(input$qc_sev, "flagged"))
                "No library in view carries a flag at these thresholds."
            else "No libraries match this selection."))
        p <- DT::datatable(f, rownames = FALSE, selection = "none",
                           colnames = c("amplicon", "library", "sampling date", "practice", "raw reads",
                                        "filtered reads", "% kept", "rarefied at", "A260/280",
                                        "A260/230", "flagged as", "severity",
                                        "what the flag says"),
                           options = list(pageLength = 10, scrollX = TRUE, scrollY = "380px",
                                          dom = "tip", autoWidth = FALSE,
                           columnDefs = dt_widths(c(70, 135, 110, 115, 85, 100, 70, 90,
                                                                   85, 85, 190, 85, 350),
                                                                  right = 5:10)))
        p <- DT::formatRound(p, columns = c("raw_reads", "reads_filtered", "rarefied_at"),
                             digits = 0, mark = ",")
        p <- DT::formatRound(p, columns = c("A260_A280", "A260_A230"), digits = 3)
        DT::formatStyle(p, "severity", fontWeight = "bold",
                        color = DT::styleEqual(c("error", "warning", "info", "passed"),
                                               c("#d55e00", "#b8860b", "#5b6bbf", "grey55")))
    })

    output$qc_flags_csv <- downloadHandler(
        filename = function() sprintf("kcbbe_qc_flags_%s.csv", format(Sys.Date(), "%Y%m%d")),
        content = function(file) data.table::fwrite(qc_flag_tbl(), file)
    )

    # ---- Alpha diversity tab ------------------------------------------------------------
    # The long table of libraries behind the box plots; the interval plot, the heatmap and the tests
    # read the published summary tables straight, because those are computed per scope by the
    # pipeline and cannot be recomputed from what is in view without redoing step 10. Each card has
    # its own rail, so the boxes can be grouped by crop while the intervals keep the whole season.
    al_x <- reactive(alpha_rows(AMP(), inp("alb", "metrics", unname(ALPHA_METRICS)),
                                cohort$libs()))

    output$al_box <- renderPlot(alpha_box_plot(al_x(), AMP(),
                                               inp("alb", "group", "farming_practices"),
                                               points = isTRUE(inp("alb", "points", TRUE))))

    # The tests of the grouping actually drawn, wrapped in HTML because the ggplot subtitle above it
    # cannot wrap, plus a plain-language reading of what those p-values may carry.
    output$al_box_note <- renderUI({
        p(class = "small text-muted",
          alpha_p_note(AMP(), inp("alb", "group", "farming_practices")),
          " A p-value is the chance of seeing a difference this size if the groups were really the",
          " same, so a small one points at a real difference and a large one means none was found.",
          " Two things keep it from being a conclusion on its own: the two cores of a plot are",
          " counted as separate samples here, and four metrics were looked at at once without a",
          " correction. They also cover every library of this amplicon, not only the ones on screen.",
          " Read them as indicative (docs/STATISTICS.md \u00a712).")
    })

    output$al_ci <- renderPlot(alpha_ci_plot(AMP(),
                                             inp("alc", "metrics", unname(ALPHA_METRICS)),
                                             cohort$libs()))

    output$al_heat <- renderPlot(alpha_heat_plot(AMP()))

    # Named apart from alpha_tests_table(), the function it calls.
    al_test_tbl <- reactive(alpha_tests_table(AMP()))

    output$al_tests <- DT::renderDT({
        p <- DT::datatable(al_test_tbl(), rownames = FALSE, selection = "none",
                           colnames = c("grouped by", "metric", "libraries", "groups", "H",
                                        "p-value", "test", "unit", "what the p is worth"),
                           options = list(pageLength = 8, scrollX = TRUE, scrollY = "300px",
                                          dom = "tip", autoWidth = FALSE,
                           columnDefs = dt_widths(c(130, 145, 80, 70, 70, 80, 145, 80,
                                                                   420), right = 3:6)))
        p <- DT::formatRound(p, columns = "kruskal_H", digits = 2)
        DT::formatRound(p, columns = "p_value", digits = 3)
    })

    output$al_tests_csv <- downloadHandler(
        filename = function() sprintf("kcbbe_alpha_tests_%s.csv", format(Sys.Date(), "%Y%m%d")),
        content = function(file) data.table::fwrite(al_test_tbl(), file)
    )

    output$al_rare <- renderPlot(alpha_rare_plot(AMP(),
                                                inp("alr", "metrics", unname(ALPHA_METRICS)),
                                                inp("alr", "group", "sampling_date"),
                                                band = isTRUE(inp("alr", "band", TRUE)),
                                                cohort = cohort$libs()))

    output$al_scatter <- renderPlot(alpha_scatter_plot(AMP(), cohort$libs()))

    # Deliberately not filtered by amplicon: this figure is the comparison between the markers.
    output$al_cross <- renderPlot(alpha_cross_plot(cohort$libs_all()))

    # ---- Taxonomy tab -------------------------------------------------------------------
    # The composition, heatmap and richness cards draw the cohort (landing tab) and carry their
    # own date on top. The rank-abundance, prevalence and resolution figures take the amplicon
    # only - their tables are published once per amplicon - and their rails say so.
    output$tx_stack <- renderPlot(tx_stack_plot(AMP(), inp("txst", "rank", "genus"),
                                                inp("txst", "top", 12), cohort$libs()))

    # The coverage sentence is a property of what is in view, so it is rebuilt with the figure; a
    # ggplot subtitle cannot hold it and a static footer would drift from the top-N slider.
    output$tx_stack_note <- renderUI({
        p(class = "small text-muted",
          tx_stack_note(AMP(), inp("txst", "rank", "genus"),
                        inp("txst", "top", 12), cohort$libs()))
    })

    output$tx_heat <- renderPlot(tx_heat_plot(AMP(), inp("txhe", "rank", "genus"),
                                              inp("txhe", "top", 30), cohort$libs()))
    output$tx_prev <- renderPlot(tx_prev_plot(AMP(), inp("txpr", "rank", "genus"),
                                              inp("txpr", "label", 12)))
    output$tx_richness <- renderPlot(tx_richness_plot(AMP(), cohort$libs()))
    output$tx_species <- renderPlot(tx_species_plot(AMP(), TX_SPECIES_N))
    output$tx_resolution <- renderPlot(tx_resolution_plot())

    # Named apart from tx_taxa_table(), the function it calls - same reason as qc_flag_tbl().
    tx_tbl <- reactive(tx_taxa_table(AMP(), inp("txta", "rank", "genus")))

    output$tx_taxa <- DT::renderDT({
        # The lookup button is display-only; do not mutate the reactive table used by the CSV download.
        d <- data.table::copy(tx_tbl())
        d[, dossier := dossier_btn("organism", taxon, AMP())]
        setcolorder(d, "dossier")
        p <- DT::datatable(d, rownames = FALSE, selection = "none", escape = FALSE,
                           colnames = c("lookup", "taxon", "sequences", "libraries",
                                        "% of libraries", "reads", "% of filtered reads",
                                        "mean % of a library", "highest % in one library",
                                        "classified down to", "phylum", "family"),
                           options = list(pageLength = 12, scrollX = TRUE, scrollY = "420px",
                                          dom = "tip", autoWidth = FALSE,
                           columnDefs = dt_widths(c(40, 230, 85, 75, 95, 90, 110, 125, 140, 110,
                                                    150, 150), right = 3:9)))
        # formatRound names the published columns; the colnames vector above is only what a reader
        # sees, and a format that names those instead errors out on the whole table
        p <- DT::formatRound(p, columns = c("n_asvs", "n_samples", "total_reads"), digits = 0,
                             mark = ",")
        p <- DT::formatRound(p, columns = c("pct_samples", "pct_of_filtered_reads"), digits = 2)
        DT::formatRound(p, columns = c("mean_sample_pct", "max_sample_pct"), digits = 2)
    })

    output$tx_taxa_csv <- downloadHandler(
        filename = function() sprintf("kcbbe_taxa_%s_%s_%s.csv", AMP(),
                                      inp("txta", "rank", "genus"), format(Sys.Date(), "%Y%m%d")),
        content = function(file) data.table::fwrite(tx_tbl(), file)
    )

    # ---- Differential abundance tab -------------------------------------------------------
    # Every card reads the published QIIME2 ANCOM-BC2 contrast. There is no counting-unit switch:
    # the upstream QIIME2 step owns the replicate unit, model and pseudo-count sensitivity analysis.
    output$da_volcano <- renderPlot(da_volcano_plot(AMP(), inp("davo", "label", 8)))
    output$da_power <- renderPlot(da_power_plot(AMP()))
    output$da_bar <- renderPlot(da_bar_plot(AMP()))
    output$da_sensitivity <- renderPlot(da_sensitivity_plot(AMP()))
    output$da_indicators <- renderPlot(da_indicator_plot(AMP(), inp("dain", "top", 6)))

    da_tbl <- reactive(da_table(AMP()))

    output$da_table <- DT::renderDT({
        p <- DT::datatable(da_tbl(), rownames = FALSE, selection = "none",
                           colnames = c("genus", "estimable", "natural-log FC", "std. error",
                                        "p-value", "q-value", "q < 0.05", "passed sensitivity",
                                        "significant", "lineages / label", "% libraries", "reads",
                                        "source"),
                           options = list(pageLength = 12, scrollX = TRUE, scrollY = "420px",
                                          dom = "tip", autoWidth = FALSE,
                           columnDefs = dt_widths(c(220, 70, 90, 75, 80, 80, 75, 110, 85,
                                                                   90, 90, 90, 300), right = 3:9)))
        p <- DT::formatRound(p, columns = c("lfc", "se"), digits = 3)
        p <- DT::formatRound(p, columns = c("pvalue", "qvalue"), digits = 4)
        p <- DT::formatRound(p, columns = c("pct_samples"), digits = 2)
        DT::formatRound(p, columns = c("n_lineages_per_label", "total_reads"), digits = 0, mark = ",")
    })

    output$da_table_csv <- downloadHandler(
        filename = function() sprintf("kcbbe_da_%s_%s.csv", AMP(), format(Sys.Date(), "%Y%m%d")),
        content = function(file) data.table::fwrite(da_tbl(), file)
    )

    # The scale and robustness rule for the imported contrast, next to the table.
    output$da_methods <- renderUI({
        t <- da_methods_note(AMP())
        shiny::validate(shiny::need(nzchar(t), ""))
        p(class = "small text-muted", t)
    })

    # ---- Functional analysis (pipeline/faprotax.R) ------------------------------------------
    # The published FAPROTAX CSVs, read through fa_rows(); the app never reruns the annotation,
    # so a missing file stops the tab with the instruction to run pipeline/faprotax.R.
    # the published FAPROTAX rows are 16S only, so they follow the picked cores, not the toggle
    fa <- reactive(fa_rows()[sample_id %in% cohort$cores()])

    observe({
        top <- fa_top_groups(fa(), 15)
        updateSelectInput(session, "fag_groups", "Groups:", choices = top, selected = head(top, 5))
    })

    output$fa_stack <- renderPlot(fa_stack_plot(fa(), inp("fas", "norm", "labelled"),
                                                inp("fas", "top", 10)))

    output$fa_samples <- renderPlot(fa_sample_plot(fa(), cohort$cores(),
                                                   inp("fams", "norm", "labelled"),
                                                   inp("fams", "top", 10)))

    output$fa_groups <- renderPlot({
        g <- inp("fag", "groups")
        if (is.null(g)) g <- head(fa_top_groups(fa()), 5)
        fa_group_box_plot(fa(), g, inp("fag", "norm", "labelled"))
    })

    output$fa_coverage <- renderPlot(fa_coverage_plot(fa()))

    output$fa_cov_table <- DT::renderDT({
        DT::datatable(fa_cov_table(fa()), rownames = FALSE, selection = "none",
                      colnames = c("library", "practice", "sampling date", "filtered reads",
                                   "% uncertain", "% confidence", "mean functions"),
                      options = list(pageLength = 12, scrollX = TRUE, dom = "t"))
    })

    # the group picker of the dossier card: the published group set does not move with the
    # selection, so the choices are filled once
    observeEvent(fa(), {
        ch <- sort(unique(fa()$group))
        updateSelectInput(session, "fa_lookup", choices = ch, selected = head(ch, 1))
    }, once = TRUE, ignoreInit = TRUE)

    observeEvent(input$fa_lookup_go, {
        g <- input$fa_lookup
        req(nzchar(g %||% ""))
        d <- list(kind = "faprotax", label = g, amp = "", note = "")
        dossier_req(d)
        showModal(tryCatch(dossier_modal(d), error = function(e) dossier_error_modal(d, e)))
    })

    # ---- PICRUSt2 subtab (dataset pipeline steps 12/12b) ------------------------------------
    # The published predictions of the dataset that ran step 12/12b (now the strat16 pilot).
    # The app reads them and never reruns the prediction, so a missing file stops the subtab
    # with the instruction to run the pipeline.
    # the published predictions are 16S only, so they follow the picked cores, not the toggle
    pic  <- reactive(pic_rows()[sample_id %in% cohort$cores()])
    picm <- reactive(pic_meta()[sample_id %in% cohort$cores()])

    output$pic_stack <- renderPlot(pic_stack_plot(pic(), picm(),
                                                  inp("pic", "marker", "ko"), inp("pic", "top", 10)))

    output$pic_practice <- renderPlot(pic_practice_plot(pic(), picm(),
                                              inp("pic_practice", "marker", "ko"), inp("pic_practice", "top", 10)))

    output$pic_nsti <- renderPlot(pic_nsti_plot(pic_nsti()[sample_id %in% cohort$cores()],
                                                picm()))

    output$pic_sum_table <- DT::renderDT({
        DT::datatable(pic_sum_table(pic_summary()), rownames = FALSE, selection = "none",
                      options = list(pageLength = 20, dom = "t"))
    })

    output$pic_da_table <- DT::renderDT({
        d <- pic_da_table(pic_da(), inp("pic_da", "term", "farming_practices"))
        d[, dossier := dossier_btn("ko", ko, "", gene)]
        setcolorder(d, "dossier")
        DT::datatable(d, rownames = FALSE, selection = "none", escape = FALSE,
                      options = list(pageLength = 20, scrollX = TRUE, dom = "t"))
    })

    # ---- What is in the selected samples ------------------------------------------------------
    output$what_summary <- DT::renderDT({
        d <- what_summary(cohort$libs_all())
        # DT's colnames are positional: keep the data in exactly the displayed order.
        setcolorder(d, c("amplicon", "sample_id", "sampling_date", "practice",
                         "reads_filtered", "observed_features", "n_genera_observed",
                         "shannon", "top_genus", "top_genus_pct"))
        p <- DT::datatable(d, rownames = FALSE, selection = "none",
                           colnames = c("amplicon", "library", "sampling date", "farming practice",
                                        "filtered reads", "observed ASVs", "genera seen",
                                        "Shannon", "top genus", "% of top genus"),
                           options = list(pageLength = 12, scrollX = TRUE, scrollY = "420px",
                                          dom = "tip", autoWidth = FALSE,
                                          columnDefs = dt_widths(c(70, 135, 110, 115, 105, 100,
                                                                   95, 75, 170, 100),
                                                                  right = 4:7)))
        p <- DT::formatRound(p, columns = "reads_filtered", digits = 0, mark = ",")
        p <- DT::formatRound(p, columns = c("observed_features", "n_genera_observed"), digits = 0)
        DT::formatRound(p, columns = c("shannon", "top_genus_pct"), digits = 2)
    })

    output$what_organism <- DT::renderDT({
        d <- what_organism(cohort$libs_all(), input$what_term)
        d[, dossier := dossier_btn("organism", taxon, amplicon)]
        # Merge() and adding the lookup button do not produce a stable display order. Set it
        # explicitly because DT's colnames are positional, not keyed to the data columns.
        setcolorder(d, c("dossier", "amplicon", "rank", "taxon", "sample_id",
                         "practice", "sampling_date", "reads", "pct"))
        DT::datatable(d, rownames = FALSE, selection = "none", escape = FALSE,
                      colnames = c("lookup", "amplicon", "rank", "taxon", "library",
                                   "farming practice", "sampling date", "reads", "% of library"),
                      options = list(pageLength = 12, scrollX = TRUE, scrollY = "420px",
                                     dom = "tip", autoWidth = FALSE,
                                     columnDefs = dt_widths(c(40, 70, 75, 230, 135, 115, 110, 80,
                                                              95), right = c(8L, 9L))))
    })

    # ---- Top organisms tab ------------------------------------------------------------------
    # The cohort's own composition: the pipeline publishes taxa_abundance per sample, and this
    # tab sums it over the picked libraries of the marker the amplicon switch is on - the same
    # sum the composition pies pool over the selection. The app sums; it never recomposes.
    topo_x <- reactive(top_organisms(AMP(), inp("topo", "rank", "genus"), cohort$libs()))

    output$topo_org <- renderPlot(top_organisms_plot(topo_x(), AMP(), inp("topo", "rank", "genus"),
                                                     inp("topo", "n", 20L), nrow(cohort$libs())))

    output$topo_table <- DT::renderDT({
        x <- topo_x()
        n <- inp("topo", "n", 20L)
        d <- x[seq_len(min(n, nrow(x))),
               .(dossier = dossier_btn("organism", taxon, AMP()), taxon, reads, pct, n_libs,
                 assigned_to, phylum, family)]
        # the display keeps the empty lineage cells empty; the download carries the raw table
        for (cc in c("assigned_to", "phylum", "family")) d[is.na(get(cc)), (cc) := ""]
        p <- DT::datatable(d, rownames = FALSE, selection = "none", escape = FALSE,
                           colnames = c("lookup", "taxon", "reads", "% of selected reads",
                                        "libraries carrying it", "classified down to",
                                        "phylum", "family"),
                           options = list(pageLength = 20, scrollX = TRUE, dom = "t",
                                          autoWidth = FALSE))
        p <- DT::formatRound(p, columns = "reads", digits = 0, mark = ",")
        DT::formatRound(p, columns = "pct", digits = 2)
    })

    # ---- Dossier modal -------------------------------------------------------------------------
    # One modal for every entry point: the info button posts {kind, label, amp, note} as an event
    # input (the page script in ui.R), the shell renders its local half immediately and the three
    # fetched sections fill in through their uiOutputs as each lookup returns (inst/lookup.R).
    # The request lives in a reactiveVal, not in input$dossier alone: the FAPROTAX card's button
    # opens the modal without a page-script click, and the fetched sections below must follow
    # whichever entry point opened the modal.
    dossier_req <- reactiveVal(NULL)
    # The modal is built inside tryCatch: if a label ever breaks the shell, the click still
    # produces a fresh modal saying so, instead of the old one staying on screen
    observeEvent(input$dossier, {
        d <- input$dossier
        req(d, !is.null(d$label), nzchar(d$label))
        dossier_req(d)
        showModal(tryCatch(dossier_modal(d), error = function(e) dossier_error_modal(d, e)))
    })

    output$dossier_src <- renderUI(dossier_src_ui(dossier_req()))
    output$dossier_img <- renderUI(dossier_img_ui(dossier_req()))
    output$dossier_lit <- renderUI(dossier_lit_ui(dossier_req()))

    output$topo_csv <- downloadHandler(
        filename = function() sprintf("kcbbe_top_organisms_%s_%s_%s.csv", AMP(),
                                      inp("topo", "rank", "genus"), format(Sys.Date(), "%Y%m%d")),
        content = function(file) data.table::fwrite(topo_x(), file)
    )

    # ---- Browse database ---------------------------------------------------------------------
    # The published tables as they are: the picker lists every table and view of the database, the
    # about card carries the pipeline's own description of the one in view, and the grid and the
    # dictionary read it straight from pipeline/out/database.db. Nothing here recomputes a model
    # or writes to the database: the browser reads through its own read-only connection and its
    # SQL is built only from names the database itself lists (inst/utils.R).
    output$db_picker <- renderUI({
        choices <- db_choices()
        all <- unlist(choices, use.names = FALSE)
        selectInput("db_name", "Table or view:", choices = choices,
                    selected = if ("samples" %in% all) "samples" else all[1])
    })

    db_name <- reactive({
        req(input$db_name)
        input$db_name
    })

    db_about_r <- reactive({
        req(input$db_name)
        db_about(db_name())
    })

    db_rows <- reactive({
        req(input$db_name, input$db_limit)
        db_fetch(db_name(), input$db_limit)
    })

    db_dict_r <- reactive({
        req(input$db_name)
        db_dictionary(db_name())
    })

    output$db_about <- renderUI({
        a <- db_about_r()
        tagList(
            p(if (is.null(a$description))
                "The pipeline publishes no description for this view; the dictionary card lists
                its columns as the database holds them."
              else a$description),
            p(class = "small text-muted",
              sprintf("%s · %s rows · %s columns",
                      if (identical(a$type, "view")) "view" else "table",
                      format(a$n_rows, big.mark = ","), format(a$n_cols))))
    })

    output$db_grid <- DT::renderDT({
        DT::datatable(db_rows(), rownames = FALSE, selection = "none",
                      options = list(pageLength = 25, scrollX = TRUE, scrollY = "480px",
                                     dom = "frtip"))
    })

    output$db_dict <- DT::renderDT({
        DT::datatable(db_dict_r(), rownames = FALSE, selection = "none",
                      colnames = c("column", "type", "description"),
                      options = list(pageLength = 12, scrollX = TRUE, scrollY = "360px",
                                     dom = "tip", autoWidth = FALSE))
    })

    output$db_csv <- downloadHandler(
        filename = function() sprintf("kcbbe_%s_%s.csv", db_name(), format(Sys.Date(), "%Y%m%d")),
        content = function(file) data.table::fwrite(db_rows(), file)
    )
}

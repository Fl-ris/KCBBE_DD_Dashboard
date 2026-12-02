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
source(if (nzchar(utils_file)) utils_file else "utils.R")


server <- function(input, output, session) {

    # Community plots: pipeline/empress/out (ASVs, taxonomy, phylogeny) and out/samples.
    output$community_tree <- renderPlot(tree_plot(input$alpha_amp))

    output$community_bar <- renderPlot(bar_plot(input$alpha_amp))

    output$community_ord <- renderPlot(ord_plot(input$alpha_amp))

    output$community_heat <- renderPlot(heat_plot(input$alpha_amp))

    output$community_alpha <- renderPlot(alpha_plot(input$alpha_amp, input$alpha_metric))

    # Species overview: Sankey flows and one pie, from out/dashboard.sqlite and composition.csv.
    tax_sel <- reactive({
        list(id = tax_rows(input$tax_amp, input$tax_arm)$sample_id,
             label = paste(input$tax_amp, if (nzchar(input$tax_arm)) input$tax_arm else "both arms",
                           sep = " \u00b7 "))
    })

    observe({
        ids <- tax_rows(input$tax_amp, input$tax_arm)$sample_id
        pies <- unique(comp_tbl()[amplicon == input$tax_amp & scope_id %in% ids,
                                 .(scope_id, label = paste0(scope_id, " \u00b7 ", arm))])
        updateSelectInput(session, "tax_sample", "Pie chart of:",
                          choices = c(setNames(pies$scope_id, pies$label), "all libraries" = "all"))
    })

    output$tax_sankey <- renderPlotly({
        sel <- tax_sel()
        validate(need(length(sel$id) > 0, "No libraries match this selection."))
        sankey_plot(sel$id, input$tax_amp, input$tax_top, sel$label)
    })

    output$tax_pie <- renderPlotly({
        pie_plot(input$tax_amp, input$tax_sample, input$tax_top)
    })

    # ---- QC tab -----------------------------------------------------------------------
    # One filtered table of libraries drives every figure, the numbers above them and the flag list,
    # so no card on the tab can disagree with another about what is in view.
    qc_x <- reactive(qc_rows(input$qc_amp, input$qc_arm, input$qc_date,
                             keep_failed = identical(input$qc_drop, "keep")))

    observe({
        updateSelectInput(session, "qc_date", "Sampling date:",
                          choices = c("all dates" = "", qc_dates(input$qc_amp)), selected = "")
    })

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
        p <- DT::datatable(step_log(input$qc_amp), rownames = FALSE, selection = "none",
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
                           colnames = c("amplicon", "library", "sampling date", "arm", "raw reads",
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
    # pipeline and cannot be recomputed from what is in view without redoing step 10.
    al_x <- reactive(alpha_rows(input$al_amp, input$al_metrics, input$al_date))

    observe({
        updateSelectInput(session, "al_date", "Sampling date:",
                          choices = c("all dates" = "", qc_dates(input$al_amp)), selected = "")
    })

    output$al_box <- renderPlot(alpha_box_plot(al_x(), input$al_amp, input$al_group,
                                              points = isTRUE(input$al_points)))

    # The tests of the grouping actually drawn, wrapped in HTML because the ggplot subtitle above it
    # cannot wrap, plus a plain-language reading of what those p-values may carry.
    output$al_box_note <- renderUI({
        p(class = "small text-muted",
          alpha_p_note(input$al_amp, input$al_group),
          " A p-value is the chance of seeing a difference this size if the groups were really the",
          " same, so a small one points at a real difference and a large one means none was found.",
          " Two things keep it from being a conclusion on its own: the two cores of a plot are",
          " counted as separate samples here, and four metrics were looked at at once without a",
          " correction. They also cover every library of this amplicon, not only the ones on screen.",
          " Read them as indicative (docs/STATISTICS.md \u00a712).")
    })

    output$al_ci <- renderPlot(alpha_ci_plot(input$al_amp, input$al_metrics, input$al_date))

    output$al_heat <- renderPlot(alpha_heat_plot(input$al_amp))

    # Named apart from alpha_tests_table(), the function it calls.
    al_test_tbl <- reactive(alpha_tests_table(input$al_amp))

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

    output$al_rare <- renderPlot(alpha_rare_plot(input$al_amp, input$al_metrics,
                                                input$al_rare_group,
                                                band = isTRUE(input$al_rare_band),
                                                dates = input$al_date))

    output$al_scatter <- renderPlot(alpha_scatter_plot(input$al_amp, input$al_date))

    # Deliberately not filtered by amplicon: this figure is the comparison between the markers.
    output$al_cross <- renderPlot(alpha_cross_plot(input$al_date))
}

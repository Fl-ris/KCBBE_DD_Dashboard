# ---- The landing tab: one sample-core selection every other tab reads -----------------------
# The cohort is the set of picked plot cores. One core id is one soil sample read on both
# amplicons, so the amplicon switch chooses which marker of the picked cores the library-level
# figures read. The practice and date menus re-pick the list; the list itself is the single source
# of truth - no card filters the selection again.

selection_ui <- function(id) {
    ns <- NS(id)
    card(card_header("Choose the samples to look at"),
         card_body(
             layout_columns(
                 col_width = 5,
                 selectInput(ns("libs"), "Sample cores:", choices = NULL, multiple = TRUE),
                 div(class = "d-flex gap-2 mt-2",
                     actionButton(ns("sel_all"), "Select all",
                                  class = "btn-sm btn-outline-secondary"),
                     actionButton(ns("sel_none"), "Clear",
                                  class = "btn-sm btn-outline-secondary"))),
             layout_columns(
                 col_width = 5, offset = 1,
                 selectInput(ns("practice"), "Select a farming practice:", choices = NULL),
                 selectInput(ns("date"), "Select a sampling date:", choices = NULL),
                 selectInput(ns("amp"), "Amplicon:",
                             c("16S (bacteria)" = "16S", "ITS (fungi)" = "ITS")),
                 uiOutput(ns("summary")))),
         card_footer(p(class = "small text-muted",
             "Picking a practice or a date replaces the list above with exactly the cores that match;",
             "the list is then free to edit by hand. The amplicon switch chooses which marker of",
             "a core the library-level figures read. The published tests (alpha, differential",
             "abundance, correlations) always cover the whole design, whatever is chosen here,",
             "and their cards say so.")))
}

#' The cohort: the picked cores and the libraries they make at the chosen amplicon. Returns
#' amp() ("16S" | "ITS"), cores() (picked sample ids), libs() (rows of all_libs() at the chosen
#' amplicon) and libs_all() (both markers of the picked cores, for the cross-marker figures).
selection_server <- function(id) {
    moduleServer(id, function(input, output, session) {
        core_rows <- reactive({
            d <- unique(all_libs()[, .(sample_id, practice, sampling_date)])
            d[order(sampling_date, sample_id)]
        })

        # the picker, once: choices with everything selected; later selection changes come only
        # from the brushes and buttons below, so nothing echoes an old value over a new one
        observe({
            d <- core_rows()
            updateSelectInput(session, "libs",
                              choices = setNames(d$sample_id,
                                                 paste(d$sample_id, d$practice, d$sampling_date,
                                                       sep = " \u00b7 ")),
                              selected = d$sample_id)
            updateSelectInput(session, "practice", choices = c("all practices" = "", FARM_LEVELS))
            updateSelectInput(session, "date",
                              choices = c("all dates" = "", sort(unique(d$sampling_date))))
        })

        # practice and date are brushes on the list: any change replaces the selection
        observe({
            a <- input$practice %||% ""
            dt <- input$date %||% ""
            d <- core_rows()
            updateSelectInput(session, "libs",
                              selected = d[(if (nzchar(a)) practice == a else TRUE) &
                                          (if (nzchar(dt)) sampling_date == dt else TRUE)]$sample_id)
        })

        observeEvent(input$sel_all,
                     updateSelectInput(session, "libs", selected = core_rows()$sample_id))
        observeEvent(input$sel_none,
                     updateSelectInput(session, "libs", selected = character(0)))

        picked <- reactive(input$libs %||% character(0))
        amp <- reactive(input$amp %||% "16S")
        libs <- reactive(all_libs()[amplicon == amp() & sample_id %in% picked()])
        libs_all <- reactive(all_libs()[sample_id %in% picked()])

        output$summary <- renderUI({
            n <- length(picked())
            p(class = if (n) NULL else "small text-muted",
              if (n) sprintf("%d of %d cores in view \u00b7 %d %s libraries",
                             n, nrow(core_rows()), nrow(libs()), amp())
              else "No cores picked - the library-level figures stay empty.")
        })

        list(amp = amp, cores = picked, libs = libs, libs_all = libs_all,
             n_cores = reactive(nrow(core_rows())))
    })
}

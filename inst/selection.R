# ---- The landing tab: one library selection every other tab reads ----------------------------
# The cohort is a set of library rows (amplicon x sample_id, both needed: one library id is one
# plot core read on both amplicons). Cards intersect it with their own amplicon picker; the arm
# filters the cards used to carry live here and only here.

selection_ui <- function(id) {
    ns <- NS(id)
    card(card_header("Choose the libraries to look at"),
         card_body(
             radioButtons(ns("mode"), NULL,
                          c("One sample" = "one",
                            "Several samples" = "several",
                            "All libraries per farming arm" = "all"),
                          selected = "all"),
             uiOutput(ns("pickers")),
             uiOutput(ns("summary"))),
         card_footer(p(class = "small text-muted",
             "The choice follows you to every other tab: the library-level figures there draw these",
             "libraries and nothing else. Amplicon pickers on the cards still apply on top, so a",
             "16S card reads the 16S libraries of the selection. The published tests (alpha,",
             "differential abundance, correlations) cover the whole design whatever is chosen here,",
             "and their cards say so.")))
}

#' The libraries of the current mode, as rows of all_libs(). Null means "pick nothing yet".
selection_server <- function(id) {
    moduleServer(id, function(input, output, session) {
        # Shiny does not hand the module an `ns`; the widgets built inside renderUI below
        # namespace their ids through it.
        ns <- session$ns

        libs <- reactive(all_libs())
        # "16S · S20240805_0001 · regenerative · 2025-04-09": the id alone does not say which
        # marker or which arm a library belongs to
        lab <- function(d) paste(d$amplicon, d$sample_id, as.character(d$arm),
                                 d$sampling_date, sep = " \u00b7 ")

        output$pickers <- renderUI({
            d <- libs()
            switch(input$mode %||% "all",
                   one = selectInput(ns("one_lib"), "Library:", choices = setNames(
                       paste(d$amplicon, d$sample_id), lab(d)), selected = NULL),
                   several = selectInput(ns("sev_libs"), "Libraries:", multiple = TRUE,
                                         choices = setNames(paste(d$amplicon, d$sample_id),
                                                            lab(d)), selected = NULL),
                   checkboxGroupInput(ns("all_arms"), "Farming arms:",
                                      choices = FARM_LEVELS, selected = FARM_LEVELS))
        })

        cohort <- reactive({
            d <- libs()
            key <- paste(d$amplicon, d$sample_id)
            m <- input$mode %||% "all"
            if (identical(m, "one")) {
                k <- input$one_lib
                if (is.null(k)) return(d[0, , drop = FALSE])
                d[key %in% k]
            } else if (identical(m, "several")) {
                k <- input$sev_libs
                if (is.null(k) || !length(k)) return(d[0, , drop = FALSE])
                d[key %in% k]
            } else {
                d[arm %in% input$all_arms]
            }
        })

        output$summary <- renderUI({
            d <- cohort()
            counts <- if (nrow(d)) paste(vapply(unique(d$amplicon), function(a) sprintf("%d %s",
                sum(d$amplicon == a), a), character(1)), collapse = " \u00b7 ") else ""
            tagList(
                p(class = if (nrow(d)) NULL else "small text-muted",
                  if (nrow(d)) sprintf("%d libraries in view - %s", nrow(d), counts) else
                      "No libraries picked yet - the library-level figures stay empty until there are some."),
                actionButton(ns("reset"), "Back to all libraries", class = "btn-sm btn-outline-secondary"))
        })

        observeEvent(input$reset, {
            updateRadioButtons(session, "mode", selected = "all")
        })

        list(mode = reactive(input$mode %||% "all"), libs = cohort)
    })
}
#' To run the dashboard.
#' @export
run_dashboard <- function() {
    shiny::runApp(system.file(package = "kcbbedashboard"))
}

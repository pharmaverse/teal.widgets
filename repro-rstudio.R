# ---------------------------------------------------------------------------
# Reproduce Lluís's PR #371 RStudio symptoms.
# Run this from the RStudio *Console* with the teal.widgets project open on the
# `canvasxpress-widget-render` branch. It loads the BRANCH source (not the
# installed package) and launches the canvasXpress example IN THE VIEWER PANE —
# the exact path Lluís used.
#
# What to watch for:
#   (1) Does the chart render at all in the Viewer pane?  (symptom #1)
#   (2) Expand the card (top-right pill), then click the ✕ / exit button.
#       Does the app go blank?                              (symptom #2)
# ---------------------------------------------------------------------------

# Load the branch code (overrides any installed teal.widgets)
devtools::load_all(".")

library(shiny)
library(canvasXpress)

cat("\n== versions ==\n")
cat("R          :", as.character(getRversion()), "\n")
cat("canvasXpress:", as.character(packageVersion("canvasXpress")), "\n")
cat("htmlwidgets :", as.character(packageVersion("htmlwidgets")), "\n")
cat("bslib       :", as.character(packageVersion("bslib")), "\n\n")

ir <- iris

ui <- bslib::page_fluid(
  tags$h4("PR #371 repro — CanvasXpress in plot_with_settings"),
  plot_with_settings_ui(id = "scatter")
)

server <- function(input, output, session) {
  plot_with_settings_srv(
    id = "scatter",
    plot_r = reactive(canvasXpress(
      data = ir,
      graphType = "Scatter2D",
      xAxis = list("Petal.Length"),
      yAxis = list("Petal.Width"),
      colorBy = "Species",
      title = "Iris - petal length vs petal width"
    )),
    height = c(416, 200, 1400)
  )
}

# Force the RStudio Viewer pane (same as clicking "Run App" -> Viewer).
viewer <- getOption("viewer", default = utils::browseURL)
shiny::runApp(
  shinyApp(ui, server),
  launch.browser = viewer
)

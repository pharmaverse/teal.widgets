# ===========================================================================
# teal.modules.clinical-style demo for PR #371
#
# Shows the two clinical displays Lluis named in pharmaverse/teal#1757 --
# Kaplan-Meier and a subgroup forest plot -- rendered as INTERACTIVE
# canvasXpress widgets through teal.widgets::plot_with_settings, with the
# module's own resize / full-screen / download chrome.
#
# The analyses (survival::coxph / survfit on the NCCTG lung-cancer ADaM-style
# data) are exactly what tm_g_km / tm_g_forest_tte compute today; only the
# FINAL render is swapped to an htmlwidget. Nothing else about the module
# changes -- that is the whole point of the PR.
#
# Run from the teal.widgets repo root, on the canvasxpress-widget-render branch:
#   source("demo-clinical.R")
# ===========================================================================

devtools::load_all(".")        # the branch's plot_with_settings
library(shiny)
library(canvasXpress)

# --- cx_forest(): subgroup data.frame -> interactive forest widget ----------
# (CanvasXpress has no "Forest" graphType; a forest is a 1-D horizontal graph
#  with per-point `error` CI decorations + a null-value reference line.)
cx_forest <- function(data, subgroup = "Subgroup", estimate = "Estimate",
                      lower = "Lower", upper = "Upper", group = NULL, n = NULL,
                      ref = 1, log_scale = TRUE, title = "Subgroup Analysis",
                      estimate_label = "Hazard Ratio (95% CI)") {
  stopifnot(is.data.frame(data))
  keep <- stats::complete.cases(data[[subgroup]], data[[estimate]],
                                data[[lower]], data[[upper]])
  data <- data[keep, , drop = FALSE]
  if (!is.null(group)) {
    grp <- as.character(data[[group]])
    data <- data[order(match(grp, unique(grp)), seq_len(nrow(data))), , drop = FALSE]
  }
  labels <- as.character(data[[subgroup]])
  est <- as.numeric(data[[estimate]]); lo <- as.numeric(data[[lower]]); hi <- as.numeric(data[[upper]])
  est_matrix <- matrix(est, nrow = 1, dimnames = list(estimate_label, labels))
  smp <- data.frame(row.names = labels, stringsAsFactors = FALSE)
  if (!is.null(group)) smp[["Variable"]] <- as.character(data[[group]])
  if (!is.null(n))     smp[["N"]] <- as.numeric(data[[n]])
  smp[["Lower"]] <- lo; smp[["Upper"]] <- hi
  decorations <- list(
    error = lapply(seq_len(nrow(data)), function(i)
      list(sample = labels[i], value = est[i], min = lo[i], max = hi[i])),
    line = list(list(value = ref, color = "rgba(120,120,120,0.9)", width = 1,
                     type = "dashed", label = paste0("Ref = ", ref), align = "right")))
  cfg <- list(graphType = "Dotplot", graphOrientation = "horizontal",
              decorations = decorations, xAxisTitle = estimate_label,
              smpTitle = "Subgroup", title = title, showLegend = FALSE,
              objectColorTransparency = 1, dotplotType = "stacked")
  if (isTRUE(log_scale)) { cfg[["setMinX"]] <- min(c(lo, ref), na.rm = TRUE); cfg[["logScaleX"]] <- 10 }
  do.call(canvasXpress::canvasXpress,
          c(list(data = est_matrix, smpAnnot = smp), cfg))
}

# --- Clinical data: NCCTG lung cancer, ADaM-style --------------------------
lung <- survival::lung
lung <- lung[stats::complete.cases(lung[, c("time", "status", "sex", "age", "ph.ecog")]), ]
lung$Event  <- as.integer(lung$status == 2)                 # 1 = death, 0 = censored
lung$Sex    <- factor(lung$sex, levels = c(1, 2), labels = c("Male", "Female"))
lung$AgeGrp <- factor(ifelse(lung$age < 65, "< 65", ">= 65"), levels = c("< 65", ">= 65"))
lung$ECOG   <- factor(paste0("ECOG ", lung$ph.ecog))

# KM input: matrix(time,status) + grouping as varAnnot (the gallery KM form)
surv_mat <- as.matrix(lung[, c("time", "Event")])
colnames(surv_mat) <- c("time", "status")
rownames(surv_mat) <- rownames(lung)
grp_annot <- data.frame(Sex = lung$Sex, row.names = rownames(lung))

km_widget <- function() {
  canvasXpress(
    data = surv_mat, varAnnot = grp_annot,
    graphType = "KaplanMeier", xAxis = "time", yAxis = "status", colorBy = "Sex",
    showKMConfidenceIntervals = TRUE, showKMMedianSurvivalTime = TRUE,
    kmRiskTable = TRUE, legendPosition = "top", legendColumns = 2,
    xAxisTitle = "Time (days)", yAxisTitle = "Survival probability",
    title = "Overall survival by sex", subtitle = "NCCTG lung cancer (n = 167)"
  )
}

# --- Subgroup forest: HR for Female vs Male within each subgroup ------------
hr_in <- function(df) {
  df <- df[stats::complete.cases(df[, c("time", "Event", "Sex")]), ]
  if (nlevels(droplevels(df$Sex)) < 2 || nrow(df) < 10) return(NULL)
  fit <- try(survival::coxph(survival::Surv(time, Event) ~ Sex, data = df), silent = TRUE)
  if (inherits(fit, "try-error")) return(NULL)
  s <- summary(fit)
  c(HR = unname(s$conf.int[1, "exp(coef)"]),
    Lower = unname(s$conf.int[1, "lower .95"]),
    Upper = unname(s$conf.int[1, "upper .95"]), N = nrow(df))
}
rows <- list()
rows[["All patients"]]        <- c(hr_in(lung), Variable = "Overall")
for (g in levels(lung$AgeGrp)) rows[[paste0("Age ", g)]] <- c(hr_in(lung[lung$AgeGrp == g, ]), Variable = "Age")
for (g in levels(lung$ECOG))   rows[[g]]                  <- c(hr_in(lung[lung$ECOG == g, ]),   Variable = "ECOG")
rows <- rows[!vapply(rows, function(x) is.null(x) || anyNA(x["HR"]), logical(1))]
forest_df <- data.frame(
  Subgroup = names(rows),
  HR    = vapply(rows, function(x) as.numeric(x["HR"]),    numeric(1)),
  Lower = vapply(rows, function(x) as.numeric(x["Lower"]), numeric(1)),
  Upper = vapply(rows, function(x) as.numeric(x["Upper"]), numeric(1)),
  N     = vapply(rows, function(x) as.numeric(x["N"]),     numeric(1)),
  Variable = vapply(rows, function(x) as.character(x["Variable"]), character(1)),
  row.names = NULL, stringsAsFactors = FALSE
)

forest_widget <- function() {
  cx_forest(forest_df, subgroup = "Subgroup", estimate = "HR",
            lower = "Lower", upper = "Upper", group = "Variable", n = "N",
            ref = 1, log_scale = TRUE,
            title = "Female vs Male - hazard ratio by subgroup",
            estimate_label = "Hazard Ratio (95% CI)")
}

# --- App: two teal.widgets cards, each an interactive clinical display ------
ui <- bslib::page_fluid(
  tags$div(
    style = "max-width:1200px;margin:14px auto;font-family:sans-serif;",
    tags$h3("Interactive clinical displays in plot_with_settings"),
    tags$p(style = "color:#555;",
      "Same KM / subgroup analysis teal.modules.clinical computes today, ",
      "rendered as interactive canvasXpress widgets. Hover for values, click to ",
      "select, double-click for the customizer, and use the card's resize / ",
      "full-screen / download controls."),
    tags$div(
      style = "display:flex;gap:16px;align-items:flex-start;",
      tags$div(style = "flex:1;", plot_with_settings_ui("km")),
      tags$div(style = "flex:1;", plot_with_settings_ui("forest"))
    )
  )
)
server <- function(input, output, session) {
  plot_with_settings_srv("km",     plot_r = reactive(km_widget()),     height = c(460, 250, 1200))
  plot_with_settings_srv("forest", plot_r = reactive(forest_widget()), height = c(460, 250, 1200))
}

options(shiny.launch.browser = TRUE)
shinyApp(ui, server)

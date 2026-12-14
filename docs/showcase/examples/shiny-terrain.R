terrain_server <- function(input, output, session) {
  height <- shiny::reactive({
    noise <- factorizednoise::fgn_scalar(input$seed, rank = input$rank)
    factorizednoise::fgn_heightmap(noise, 100, 100, dimension = 3,
      fixed = c(`3` = input$control), scale = .035, octaves = input$octaves, mode = "ridged")
  })
  output$terrain <- plotly::renderPlotly(
    plotly::plot_ly(z = height(), type = "surface", colorscale = "Earth", showscale = FALSE)
  )
}

if (sys.nframe() == 0L) {
  ui <- shiny::fluidPage(
    shiny::titlePanel("Explore a live FGN height map"),
    shiny::sidebarLayout(
      shiny::sidebarPanel(
        shiny::numericInput("seed", "Seed", 2026, min = 0, step = 1),
        shiny::sliderInput("rank", "Rank", 1, 8, 4, step = 1),
        shiny::sliderInput("octaves", "Octaves", 1, 6, 4, step = 1),
        shiny::sliderInput("control", "Third coordinate", 0, 3, .41, step = .02)
      ),
      shiny::mainPanel(plotly::plotlyOutput("terrain", height = "76vh"))
    )
  )
  shiny::runApp(shiny::shinyApp(ui, terrain_server))
}

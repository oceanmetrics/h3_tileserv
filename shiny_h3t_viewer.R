# shiny_h3t_viewer.R
# R Shiny application for viewing H3T tiles using mapgl

library(shiny)
library(mapgl)
library(bslib)
library(htmltools)

# Source the add_h3t_source functions
source("add_h3t_source.R")

# Define UI
ui <- page_sidebar(
  title = "H3T Marine Species Viewer",
  theme = bs_theme(
    version = 5,
    bootswatch = "flatly",
    primary = "#3388ff"
  ),
  
  sidebar = sidebar(
    width = 350,
    
    # API Configuration
    card(
      card_header("🔧 API Configuration"),
      card_body(
        textInput(
          "api_url",
          "API Endpoint",
          value = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t"
        ),
        textInput(
          "db_path",
          "Database Path",
          value = "/tmp/test_marine_data.duckdb"
        )
      )
    ),
    
    # Query Selection
    card(
      card_header("📊 Data Query"),
      card_body(
        selectInput(
          "query_type",
          "Query Type",
          choices = list(
            "Species Richness" = "species",
            "Observation Count" = "observations",
            "Temperature" = "temperature",
            "Depth Analysis" = "depth",
            "Seasonal Analysis" = "seasonal",
            "Custom SQL" = "custom"
          ),
          selected = "species"
        ),
        
        conditionalPanel(
          condition = "input.query_type == 'custom'",
          textAreaInput(
            "custom_sql",
            "Custom SQL Query",
            value = "",
            rows = 6,
            width = "100%",
            placeholder = "SELECT h3_res8 as h3, ... FROM observations"
          )
        ),
        
        conditionalPanel(
          condition = "input.query_type == 'seasonal'",
          selectInput(
            "season",
            "Season",
            choices = c("Spring", "Summer", "Fall", "Winter"),
            selected = "Summer"
          )
        )
      )
    ),
    
    # Style Options
    card(
      card_header("🎨 Visualization"),
      card_body(
        selectInput(
          "color_scheme",
          "Color Scheme",
          choices = list(
            "Reds" = "reds",
            "Blues" = "blues",
            "Greens" = "greens",
            "Viridis" = "viridis",
            "Plasma" = "plasma"
          ),
          selected = "reds"
        ),
        
        sliderInput(
          "opacity",
          "Fill Opacity",
          min = 0,
          max = 1,
          value = 0.7,
          step = 0.1
        ),
        
        sliderInput(
          "h3_resolution",
          "H3 Resolution",
          min = 4,
          max = 10,
          value = 8,
          step = 1
        )
      )
    ),
    
    # Update Button
    actionButton(
      "update_map",
      "Update Map",
      class = "btn-primary",
      width = "100%"
    ),
    
    # Map Info
    card(
      card_header("ℹ️ Map Info"),
      card_body(
        uiOutput("map_info")
      )
    )
  ),
  
  # Main map panel
  card(
    card_body(
      padding = 0,
      mapgl::maplibreOutput("map", height = "calc(100vh - 100px)")
    )
  )
)

# Define server logic
server <- function(input, output, session) {
  
  # Reactive SQL query builder
  get_sql_query <- reactive({
    
    season_dates <- list(
      Spring = c("2024-03-01", "2024-05-31"),
      Summer = c("2024-06-01", "2024-08-31"),
      Fall = c("2024-09-01", "2024-11-30"),
      Winter = c("2024-12-01", "2024-02-28")
    )
    
    queries <- list(
      species = sprintf(
        "SELECT 
          h3_res%d as h3,
          COUNT(DISTINCT species_id) as species_richness,
          COUNT(*) as obs_count,
          AVG(temperature) as avg_temp
        FROM observations
        WHERE quality_flag = 'VALIDATED'
        GROUP BY h3_res%d
        HAVING COUNT(DISTINCT species_id) >= 2",
        input$h3_resolution,
        input$h3_resolution
      ),
      
      observations = sprintf(
        "SELECT 
          h3_res%d as h3,
          COUNT(*) as observation_count,
          AVG(temperature) as avg_temp,
          AVG(depth_m) as avg_depth
        FROM observations
        WHERE quality_flag = 'VALIDATED'
        GROUP BY h3_res%d",
        input$h3_resolution,
        input$h3_resolution
      ),
      
      temperature = sprintf(
        "SELECT 
          h3_res%d as h3,
          AVG(temperature) as avg_temperature,
          MIN(temperature) as min_temp,
          MAX(temperature) as max_temp,
          COUNT(*) as obs_count
        FROM observations
        WHERE quality_flag = 'VALIDATED'
        GROUP BY h3_res%d",
        input$h3_resolution,
        input$h3_resolution
      ),
      
      depth = sprintf(
        "SELECT 
          h3_res%d as h3,
          AVG(depth_m) as avg_depth,
          MIN(depth_m) as min_depth,
          MAX(depth_m) as max_depth,
          COUNT(*) as obs_count
        FROM observations
        WHERE quality_flag = 'VALIDATED'
        GROUP BY h3_res%d",
        input$h3_resolution,
        input$h3_resolution
      ),
      
      seasonal = sprintf(
        "SELECT 
          h3_res%d as h3,
          COUNT(DISTINCT species_id) as species_richness,
          COUNT(*) as obs_count,
          AVG(temperature) as avg_temp,
          '%s' as season
        FROM observations
        WHERE quality_flag = 'VALIDATED'
          AND observation_date BETWEEN '%s' AND '%s'
        GROUP BY h3_res%d",
        input$h3_resolution,
        input$season,
        season_dates[[input$season]][1],
        season_dates[[input$season]][2],
        input$h3_resolution
      )
    )
    
    if (input$query_type == "custom") {
      return(input$custom_sql)
    }
    
    queries[[input$query_type]]
  })
  
  # Get color scale based on selected scheme
  get_color_scale <- reactive({
    
    schemes <- list(
      reds = c("#fee5d9", "#fcae91", "#fb6a4a", "#de2d26", "#a50f15"),
      blues = c("#eff3ff", "#bdd7e7", "#6baed6", "#3182bd", "#08519c"),
      greens = c("#edf8e9", "#bae4b3", "#74c476", "#31a354", "#006d2c"),
      viridis = c("#440154", "#414487", "#2a788e", "#22a884", "#7ad151"),
      plasma = c("#0d0887", "#7e03a8", "#cc4778", "#f89540", "#f0f921")
    )
    
    schemes[[input$color_scheme]]
  })
  
  # Properties to include based on query type
  get_properties <- reactive({
    props <- switch(
      input$query_type,
      species = "species_richness,obs_count,avg_temp",
      observations = "observation_count,avg_temp,avg_depth",
      temperature = "avg_temperature,min_temp,max_temp,obs_count",
      depth = "avg_depth,min_depth,max_depth,obs_count",
      seasonal = "species_richness,obs_count,avg_temp,season",
      custom = "species_richness,obs_count,observation_count,avg_temp,avg_temperature,avg_depth"
    )
    props
  })
  
  # Initial map
  output$map <- mapgl::renderMaplibre({
    mapgl::maplibre(
      style = mapgl::basemap_style("carto-positron"),
      center = c(-70, 40),  # North Atlantic
      zoom = 6,
      pitch = 0,
      bearing = 0
    )
  })
  
  # Update map when button is clicked
  observeEvent(input$update_map, {
    
    sql_query <- get_sql_query()
    colors <- get_color_scale()
    props <- get_properties()
    
    # Create color expression based on query type
    value_property <- switch(
      input$query_type,
      species = "species_richness",
      observations = "observation_count",
      temperature = "avg_temperature",
      depth = "avg_depth",
      seasonal = "species_richness",
      custom = "species_richness"
    )
    
    # Define color breaks
    breaks <- switch(
      input$query_type,
      species = c(2, 5, 10, 15),
      observations = c(10, 50, 100, 200),
      temperature = c(8, 12, 16, 20),
      depth = c(20, 40, 60, 80),
      seasonal = c(2, 5, 10, 15),
      custom = c(1, 5, 10, 20)
    )
    
    # Create MapLibre color expression
    color_expr <- list(
      "interpolate",
      list("linear"),
      list("coalesce", list("get", value_property), 0),
      breaks[1], colors[1],
      breaks[2], colors[2],
      breaks[3], colors[3],
      breaks[4], colors[4]
    )
    
    # Update map with new H3T source
    mapgl::maplibre_proxy("map") |>
      # Remove existing layers
      mapgl::remove_layer("h3-fill") |>
      mapgl::remove_layer("h3-outline") |>
      mapgl::remove_source("h3-tiles") |>
      # Add new source
      add_h3t_source(
        source_id = "h3-tiles",
        url = input$api_url,
        query_params = list(
          db = input$db_path,
          sql = sql_query,
          properties = props,
          h3_col = "h3"
        ),
        minzoom = 3,
        maxzoom = 14
      ) |>
      # Add fill layer
      mapgl::add_fill_layer(
        id = "h3-fill",
        source = "h3-tiles",
        source_layer = "default",
        fill_color = color_expr,
        fill_opacity = input$opacity
      ) |>
      # Add outline layer
      mapgl::add_line_layer(
        id = "h3-outline",
        source = "h3-tiles",
        source_layer = "default",
        line_color = "#ffffff",
        line_width = 0.5,
        line_opacity = 0.3
      )
  })
  
  # Update map info
  output$map_info <- renderUI({
    tagList(
      tags$div(
        style = "font-size: 13px;",
        tags$strong("Query Type: "), 
        tags$span(names(which(c(
          species = "Species Richness",
          observations = "Observation Count",
          temperature = "Temperature",
          depth = "Depth Analysis",
          seasonal = "Seasonal Analysis",
          custom = "Custom SQL"
        ) == input$query_type))),
        tags$br(),
        tags$strong("H3 Resolution: "), 
        tags$span(input$h3_resolution),
        tags$br(),
        tags$strong("Color Scheme: "), 
        tags$span(input$color_scheme)
      )
    )
  })
  
  # Auto-update on first load
  observe({
    # Trigger update after short delay to ensure map is initialized
    invalidateLater(1000, session)
    isolate({
      if (is.null(input$update_map) || input$update_map == 0) {
        shinyjs::click("update_map")
      }
    })
  })
}

# Run the application
shinyApp(ui = ui, server = server)

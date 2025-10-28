# H3T Visualization Examples

Complete guide for visualizing H3T tiles using MapLibre GL JS and R Shiny with mapgl.

## 📚 Table of Contents

1. [MapLibre GL JS Examples](#maplibre-gl-js-examples)
2. [R Shiny with mapgl Examples](#r-shiny-with-mapgl-examples)
3. [Advanced Patterns](#advanced-patterns)

---

## MapLibre GL JS Examples

### Basic Setup

The HTML file `maplibre_h3t_viewer.html` provides a complete interactive viewer. Key features:

- **h3j-h3t Plugin Integration**: Automatically handles H3 geometry rendering
- **Dynamic Query Builder**: Switch between preset queries
- **Interactive Controls**: Modify API endpoint, database path, and SQL queries
- **Click Popups**: View H3 cell properties
- **Legend**: Visual guide for data values

### Using the Viewer

```bash
# 1. Start the H3T API server
Rscript plumber.R

# 2. Create sample data
Rscript test_h3_api.R

# 3. Open maplibre_h3t_viewer.html in browser
open maplibre_h3t_viewer.html
```

### Custom Integration Example

```html
<!DOCTYPE html>
<html>
<head>
    <script src="https://unpkg.com/maplibre-gl@4/dist/maplibre-gl.js"></script>
    <link href="https://unpkg.com/maplibre-gl@4/dist/maplibre-gl.css" rel="stylesheet">
    <script src="https://unpkg.com/h3j-h3t@latest/dist/h3t.js"></script>
</head>
<body>
    <div id="map" style="width: 100%; height: 600px;"></div>
    
    <script>
        const map = new maplibregl.Map({
            container: 'map',
            style: 'https://basemaps.cartocdn.com/gl/positron-gl-style/style.json',
            center: [-70, 40],
            zoom: 6
        });
        
        map.on('load', () => {
            // Your H3T API endpoint
            const apiUrl = 'http://localhost:8000/tiles/{z}/{x}/{y}.h3t';
            
            // Query parameters
            const params = new URLSearchParams({
                db: '/path/to/marine.duckdb',
                sql: `
                    SELECT 
                        h3_latlng_to_cell(latitude, longitude, 8) as h3,
                        COUNT(*) as obs_count,
                        COUNT(DISTINCT species_id) as species_richness
                    FROM observations
                    WHERE quality_flag = 'VALIDATED'
                    GROUP BY h3
                `,
                properties: 'obs_count,species_richness'
            });
            
            const tileUrl = `${apiUrl}?${params.toString()}`;
            
            // Add H3T source
            map.addSource('marine-obs', {
                type: 'vector',
                tiles: [tileUrl],
                minzoom: 0,
                maxzoom: 14
            });
            
            // Add fill layer with data-driven styling
            map.addLayer({
                id: 'marine-obs-fill',
                type: 'fill',
                source: 'marine-obs',
                'source-layer': 'default',
                paint: {
                    'fill-color': [
                        'interpolate',
                        ['linear'],
                        ['get', 'species_richness'],
                        1, '#fee5d9',
                        5, '#fcae91',
                        10, '#fb6a4a',
                        15, '#cb181d'
                    ],
                    'fill-opacity': 0.7
                }
            });
            
            // Add outline
            map.addLayer({
                id: 'marine-obs-outline',
                type: 'line',
                source: 'marine-obs',
                'source-layer': 'default',
                paint: {
                    'line-color': '#fff',
                    'line-width': 1
                }
            });
            
            // Add click popup
            map.on('click', 'marine-obs-fill', (e) => {
                const props = e.features[0].properties;
                
                new maplibregl.Popup()
                    .setLngLat(e.lngLat)
                    .setHTML(`
                        <strong>H3 Cell Data</strong><br>
                        Observations: ${props.obs_count}<br>
                        Species Richness: ${props.species_richness}
                    `)
                    .addTo(map);
            });
        });
    </script>
</body>
</html>
```

### Multiple H3T Layers Example

```javascript
// Add multiple themed layers
const layers = [
    {
        id: 'temperature',
        sql: 'SELECT h3, AVG(temperature) as avg_temp FROM obs GROUP BY h3',
        property: 'avg_temp',
        colors: ['#2166ac', '#4393c3', '#92c5de', '#d1e5f0', '#fddbc7', '#f4a582', '#d6604d', '#b2182b']
    },
    {
        id: 'depth',
        sql: 'SELECT h3, AVG(depth_m) as avg_depth FROM obs GROUP BY h3',
        property: 'avg_depth',
        colors: ['#f7fbff', '#deebf7', '#c6dbef', '#9ecae1', '#6baed6', '#4292c6', '#2171b5', '#084594']
    }
];

layers.forEach(layer => {
    const params = new URLSearchParams({
        db: '/data/marine.duckdb',
        sql: layer.sql,
        properties: layer.property
    });
    
    map.addSource(layer.id, {
        type: 'vector',
        tiles: [`http://localhost:8000/tiles/{z}/{x}/{y}.h3t?${params}`]
    });
    
    map.addLayer({
        id: `${layer.id}-fill`,
        type: 'fill',
        source: layer.id,
        'source-layer': 'default',
        paint: {
            'fill-color': [
                'interpolate',
                ['linear'],
                ['get', layer.property],
                ...layer.colors.flatMap((c, i) => [i, c])
            ],
            'fill-opacity': 0.6
        }
    });
});
```

---

## R Shiny with mapgl Examples

### Basic Shiny App

The file `shiny_h3t_viewer.R` provides a complete interactive Shiny application with:

- **Query Builder**: Multiple preset queries and custom SQL
- **Dynamic Styling**: Change colors, opacity, and H3 resolution
- **MapLibre Integration**: Uses mapgl's `maplibre()` function
- **Real-time Updates**: Refresh map without page reload

### Running the Shiny App

```r
# Install required packages
install.packages(c("shiny", "mapgl", "bslib", "htmltools"))

# Run the app
shiny::runApp("shiny_h3t_viewer.R")
```

### Minimal Shiny Example

```r
library(shiny)
library(mapgl)

# Source the add_h3t_source function
source("add_h3t_source.R")

ui <- fluidPage(
  titlePanel("Marine Species H3 Map"),
  
  sidebarLayout(
    sidebarPanel(
      selectInput("species", "Species", 
                  choices = c("Atlantic Cod", "Humpback Whale", 
                              "Harbor Seal", "Atlantic Salmon")),
      actionButton("update", "Update Map")
    ),
    
    mainPanel(
      mapgl::maplibreOutput("map", height = "600px")
    )
  )
)

server <- function(input, output, session) {
  
  output$map <- mapgl::renderMaplibre({
    mapgl::maplibre(
      style = mapgl::basemap_style("carto-positron"),
      center = c(-70, 40),
      zoom = 6
    )
  })
  
  observeEvent(input$update, {
    
    sql <- sprintf("
      SELECT 
        h3_res8 as h3,
        COUNT(*) as obs_count
      FROM observations
      WHERE species_name = '%s'
        AND quality_flag = 'VALIDATED'
      GROUP BY h3_res8
    ", input$species)
    
    mapgl::maplibre_proxy("map") |>
      remove_layer("species-layer") |>
      remove_source("species-data") |>
      add_h3t_source(
        source_id = "species-data",
        url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
        query_params = list(
          db = "/tmp/test_marine_data.duckdb",
          sql = sql,
          properties = "obs_count"
        )
      ) |>
      mapgl::add_fill_layer(
        id = "species-layer",
        source = "species-data",
        source_layer = "default",
        fill_color = list(
          "interpolate", list("linear"),
          list("get", "obs_count"),
          1, "#fee5d9",
          10, "#fcae91",
          50, "#fb6a4a",
          100, "#cb181d"
        ),
        fill_opacity = 0.7
      )
  })
}

shinyApp(ui, server)
```

### Shiny with Multiple Layers and Toggle

```r
library(shiny)
library(mapgl)
source("add_h3t_source.R")

ui <- fluidPage(
  titlePanel("Marine Environmental Layers"),
  
  sidebarLayout(
    sidebarPanel(
      checkboxGroupInput(
        "layers",
        "Display Layers",
        choices = c(
          "Species Richness" = "species",
          "Temperature" = "temperature",
          "Chlorophyll" = "chlorophyll",
          "Depth" = "depth"
        ),
        selected = "species"
      ),
      
      sliderInput("opacity", "Opacity", 0, 1, 0.7, 0.1)
    ),
    
    mainPanel(
      mapgl::maplibreOutput("map", height = "700px")
    )
  )
)

server <- function(input, output, session) {
  
  layer_configs <- list(
    species = list(
      sql = "SELECT h3, COUNT(DISTINCT species_id) as richness FROM obs GROUP BY h3",
      property = "richness",
      colors = c("#fee5d9", "#fcae91", "#fb6a4a", "#cb181d")
    ),
    temperature = list(
      sql = "SELECT h3, AVG(temperature) as temp FROM obs GROUP BY h3",
      property = "temp",
      colors = c("#2166ac", "#92c5de", "#fddbc7", "#b2182b")
    ),
    chlorophyll = list(
      sql = "SELECT h3, AVG(chlorophyll) as chl FROM env GROUP BY h3",
      property = "chl",
      colors = c("#f7fcf5", "#c7e9c0", "#74c476", "#006d2c")
    ),
    depth = list(
      sql = "SELECT h3, AVG(depth_m) as depth FROM obs GROUP BY h3",
      property = "depth",
      colors = c("#f7fbff", "#9ecae1", "#4292c6", "#084594")
    )
  )
  
  output$map <- mapgl::renderMaplibre({
    mapgl::maplibre(
      style = mapgl::basemap_style("carto-positron"),
      center = c(-70, 40),
      zoom = 6
    )
  })
  
  observe({
    # Get currently selected layers
    selected <- input$layers
    all_layers <- names(layer_configs)
    
    proxy <- mapgl::maplibre_proxy("map")
    
    # Add/update selected layers
    for (layer_id in selected) {
      config <- layer_configs[[layer_id]]
      
      proxy <- proxy |>
        remove_layer(paste0(layer_id, "-fill")) |>
        remove_source(layer_id) |>
        add_h3t_source(
          source_id = layer_id,
          url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
          query_params = list(
            db = "/tmp/test_marine_data.duckdb",
            sql = config$sql,
            properties = config$property
          )
        ) |>
        mapgl::add_fill_layer(
          id = paste0(layer_id, "-fill"),
          source = layer_id,
          source_layer = "default",
          fill_color = list(
            "interpolate", list("linear"),
            list("get", config$property),
            1, config$colors[1],
            5, config$colors[2],
            10, config$colors[3],
            20, config$colors[4]
          ),
          fill_opacity = input$opacity
        )
    }
    
    # Remove unselected layers
    to_remove <- setdiff(all_layers, selected)
    for (layer_id in to_remove) {
      proxy <- proxy |>
        remove_layer(paste0(layer_id, "-fill")) |>
        remove_source(layer_id)
    }
    
    proxy
  })
}

shinyApp(ui, server)
```

---

## Advanced Patterns

### Pattern 1: Time Series Animation

```r
library(shiny)
library(mapgl)
source("add_h3t_source.R")

# Animate through months
ui <- fluidPage(
  titlePanel("Temporal Marine Species Distribution"),
  
  sidebarPanel(
    sliderInput("month", "Month", 1, 12, 1, 
                animate = animationOptions(interval = 1000)),
    textOutput("current_month")
  ),
  
  mainPanel(
    mapgl::maplibreOutput("map", height = "600px")
  )
)

server <- function(input, output, session) {
  
  output$map <- mapgl::renderMaplibre({
    mapgl::maplibre(
      style = mapgl::basemap_style("carto-dark"),
      center = c(-70, 40),
      zoom = 6
    )
  })
  
  observe({
    sql <- sprintf("
      SELECT 
        h3_res8 as h3,
        COUNT(*) as obs_count,
        COUNT(DISTINCT species_id) as richness
      FROM observations
      WHERE EXTRACT(MONTH FROM observation_date) = %d
        AND quality_flag = 'VALIDATED'
      GROUP BY h3_res8
    ", input$month)
    
    mapgl::maplibre_proxy("map") |>
      remove_layer("temporal-layer") |>
      remove_source("temporal-data") |>
      add_h3t_source(
        source_id = "temporal-data",
        url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
        query_params = list(
          db = "/tmp/test_marine_data.duckdb",
          sql = sql,
          properties = "obs_count,richness"
        )
      ) |>
      mapgl::add_fill_layer(
        id = "temporal-layer",
        source = "temporal-data",
        source_layer = "default",
        fill_color = list(
          "interpolate", list("linear"),
          list("get", "obs_count"),
          1, "#440154",
          50, "#31688e",
          100, "#35b779",
          200, "#fde724"
        ),
        fill_opacity = 0.8
      )
  })
  
  output$current_month <- renderText({
    month.name[input$month]
  })
}
```

### Pattern 2: Comparison View (Split Screen)

```r
# Two maps side-by-side comparing different time periods or species
ui <- fluidPage(
  titlePanel("Side-by-Side Comparison"),
  
  fluidRow(
    column(6, 
      h4("2023 Data"),
      mapgl::maplibreOutput("map1", height = "600px")
    ),
    column(6,
      h4("2024 Data"),
      mapgl::maplibreOutput("map2", height = "600px")
    )
  )
)

server <- function(input, output, session) {
  
  create_map <- function(year, output_id) {
    sql <- sprintf("
      SELECT 
        h3_res8 as h3,
        COUNT(DISTINCT species_id) as richness
      FROM observations
      WHERE EXTRACT(YEAR FROM observation_date) = %d
      GROUP BY h3_res8
    ", year)
    
    mapgl::maplibre(
      style = mapgl::basemap_style("carto-positron"),
      center = c(-70, 40),
      zoom = 6
    ) |>
      add_h3t_source(
        source_id = paste0("data-", year),
        url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
        query_params = list(
          db = "/tmp/test_marine_data.duckdb",
          sql = sql,
          properties = "richness"
        )
      ) |>
      mapgl::add_fill_layer(
        id = paste0("layer-", year),
        source = paste0("data-", year),
        source_layer = "default",
        fill_color = list(
          "interpolate", list("linear"),
          list("get", "richness"),
          1, "#fee5d9",
          5, "#fcae91",
          10, "#fb6a4a",
          15, "#cb181d"
        ),
        fill_opacity = 0.7
      )
  }
  
  output$map1 <- mapgl::renderMaplibre({
    create_map(2023, "map1")
  })
  
  output$map2 <- mapgl::renderMaplibre({
    create_map(2024, "map2")
  })
}
```

### Pattern 3: Dashboard with Statistics

```r
library(shiny)
library(mapgl)
library(plotly)
library(DBI)
library(duckdb)
source("add_h3t_source.R")

ui <- fluidPage(
  titlePanel("Marine Species Dashboard"),
  
  fluidRow(
    column(3,
      valueBoxOutput("total_obs"),
      valueBoxOutput("total_species"),
      valueBoxOutput("avg_richness")
    ),
    column(9,
      mapgl::maplibreOutput("map", height = "400px")
    )
  ),
  
  fluidRow(
    column(12,
      plotlyOutput("richness_histogram", height = "300px")
    )
  )
)

server <- function(input, output, session) {
  
  # Connect to database
  con <- reactive({
    dbConnect(duckdb::duckdb(), "/tmp/test_marine_data.duckdb")
  })
  
  # Get statistics
  stats <- reactive({
    dbGetQuery(con(), "
      SELECT 
        COUNT(*) as total_obs,
        COUNT(DISTINCT species_id) as total_species,
        AVG(richness) as avg_richness
      FROM (
        SELECT 
          h3_res8,
          COUNT(DISTINCT species_id) as richness
        FROM observations
        WHERE quality_flag = 'VALIDATED'
        GROUP BY h3_res8
      )
    ")
  })
  
  output$total_obs <- renderValueBox({
    valueBox(
      format(stats()$total_obs, big.mark = ","),
      "Total Observations",
      icon = icon("fish")
    )
  })
  
  # ... more statistics boxes
  
  output$map <- mapgl::renderMaplibre({
    mapgl::maplibre(
      style = mapgl::basemap_style("carto-positron"),
      center = c(-70, 40),
      zoom = 6
    ) |>
      add_h3t_source(
        source_id = "species-data",
        url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
        query_params = list(
          db = "/tmp/test_marine_data.duckdb",
          sql = "SELECT h3_res8 as h3, COUNT(DISTINCT species_id) as richness FROM observations GROUP BY h3_res8",
          properties = "richness"
        )
      ) |>
      mapgl::add_fill_layer(
        id = "species-layer",
        source = "species-data",
        source_layer = "default",
        fill_color = h3t_color_scale(
          property = "richness",
          breaks = c(1, 5, 10, 15, 20),
          colors = c("#fee5d9", "#fcae91", "#fb6a4a", "#de2d26", "#a50f15")
        ),
        fill_opacity = 0.7
      )
  })
  
  onStop(function() {
    dbDisconnect(con(), shutdown = TRUE)
  })
}
```

---

## 🚀 Quick Start Summary

### For MapLibre GL JS:
```bash
# 1. Start API
Rscript plumber.R

# 2. Open viewer
open maplibre_h3t_viewer.html
```

### For R Shiny:
```r
# 1. Start API (in separate terminal)
Rscript plumber.R

# 2. Run Shiny app
shiny::runApp("shiny_h3t_viewer.R")
```

## 📖 Further Reading

- [MapLibre GL JS Documentation](https://maplibre.org/maplibre-gl-js-docs/api/)
- [h3j-h3t Plugin](https://github.com/INSPIDE/h3j-h3t)
- [mapgl Package](https://walker-data.com/mapgl/)
- [Uber H3](https://h3geo.org/)
- [DuckDB Spatial](https://duckdb.org/docs/extensions/spatial.html)

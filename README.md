# H3 Tile Server API (Plumber2)

A modern Plumber2-based REST API for serving Uber H3 hexagon identifiers in the h3t vector tile format, with integrated DuckDB support for both local and remote data sources. Includes complete visualization examples using MapLibre GL JS and R Shiny with mapgl.

## Features

- **Plumber2 Framework**: Modern async-capable REST API
- **Vector Tile Format**: Serves H3 data in the `.h3t` format (based on [h3j-h3t spec](https://github.com/INSPIDE/h3j-h3t))
- **DuckDB Integration**: Query local or remote DuckDB databases and Parquet files
- **Custom SQL Queries**: Execute arbitrary SQL with spatial filtering
- **Tile-based Access**: Standard web mapping tile pattern `/z/x/y.h3t`
- **H3 Resolution Control**: Aggregate or filter to specific H3 resolutions
- **Property Selection**: Include custom properties in the response
- **Remote Data Support**: Works with HTTP, HTTPS, S3, GCS, and R2 URLs
- **MapLibre GL JS Integration**: Complete HTML viewer with h3j-h3t plugin
- **R Shiny Support**: Interactive mapgl-based visualization with custom `add_h3t_source()` function

## Visualization Components

### MapLibre GL JS
- **Interactive HTML Viewer** (`maplibre_h3t_viewer.html`)
- h3j-h3t plugin integration
- Dynamic query builder
- Click popups and legends

### R Shiny with mapgl
- **Full-featured Shiny App** (`shiny_h3t_viewer.R`)
- Custom `add_h3t_source()` function for mapgl
- Multiple query presets
- Real-time layer updates
- Color scheme selection

## Installation

### Prerequisites

```r
install.packages(c("plumber2", "duckdb", "jsonlite", "h3jsr"))

# For visualization examples
install.packages(c("mapgl", "shiny", "bslib", "htmltools"))
```

### DuckDB Extensions

The API automatically installs and loads these DuckDB extensions:
- `httpfs` - For remote file access
- `spatial` - For spatial operations
- `h3` (from community) - For H3 operations

## Quick Start

### 1. Start the Server

```r

# In R
library(plumber2)
pa <- api("plumber.R")
pa |> 
  api_run()
```

Or use the run script:

```bash
Rscript run_h3_api.R
```

### 2. Make a Request

```bash
curl "http://localhost:8080/tiles/6/20/30.h3t?db=/path/to/data.duckdb&sql=SELECT%20h3_index%20as%20h3%20FROM%20species_observations"
```

## API Endpoints

### GET `/tiles/{z}/{x}/{y}.h3t`

Retrieve H3 hexagons for a specific map tile.

#### Path Parameters

- `z` (integer): Zoom level (0-15)
- `x` (integer): Tile X coordinate
- `y` (integer): Tile Y coordinate

#### Query Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `db` | string | Yes | Path to DuckDB file or remote URL |
| `sql` | string | Yes | SQL query returning H3 cells |
| `h3_col` | string | No | Name of H3 column (default: "h3") |
| `properties` | string | No | Comma-separated properties to include |
| `h3_resolution` | integer | No | Target H3 resolution for aggregation |

### GET `/health`

Health check endpoint.

### GET `/bounds/{z}/{x}/{y}`

Get geographic bounds for a tile (debugging).

## Usage Examples

### Example 1: Basic Query - Local DuckDB

```r
# Query H3 cells from local database
url <- "http://localhost:8000/tiles/8/50/75.h3t"
params <- list(
  db = "/data/marine_species.duckdb",
  sql = "SELECT h3_index as h3, species_count FROM observations"
)

response <- httr::GET(url, query = params)
data <- jsonlite::fromJSON(httr::content(response, "text"))
```

### Example 2: Remote Parquet File with Aggregation

```r
# Aggregate points to H3 cells from remote Parquet
sql_query <- "
  SELECT 
    h3_latlng_to_cell(latitude, longitude, 9) as h3,
    COUNT(*) as obs_count,
    AVG(temperature) as avg_temp
  FROM read_parquet('https://data.example.com/observations.parquet')
  GROUP BY h3
"

url <- "http://localhost:8000/tiles/7/35/48.h3t"
params <- list(
  db = "https://data.example.com/observations.parquet",
  sql = sql_query,
  properties = "obs_count,avg_temp"
)
```

### Example 3: S3 Data with H3 Resolution Control

```r
# Query S3 data and aggregate to resolution 6
sql_query <- "
  SELECT 
    h3_cell,
    species_name,
    COUNT(*) as count
  FROM read_parquet('s3://marine-data/species/*.parquet')
  WHERE year = 2024
  GROUP BY h3_cell, species_name
"

url <- "http://localhost:8000/tiles/5/10/12.h3t"
params <- list(
  db = "s3://marine-data/species.duckdb",
  sql = sql_query,
  h3_col = "h3_cell",
  h3_resolution = 6,  # Aggregate to resolution 6
  properties = "species_name,count"
)
```

### Example 4: Complex Spatial-Temporal Query

```r
# Marine species observations with environmental data
sql_query <- "
  WITH species_h3 AS (
    SELECT 
      h3_latlng_to_cell(latitude, longitude, 8) as h3,
      species_id,
      observation_date,
      COUNT(*) as obs_count
    FROM read_parquet('s3://marine-obs/observations.parquet')
    WHERE observation_date BETWEEN '2024-01-01' AND '2024-12-31'
      AND quality_flag = 'VALIDATED'
    GROUP BY h3, species_id, observation_date
  ),
  with_richness AS (
    SELECT 
      h3,
      COUNT(DISTINCT species_id) as species_richness,
      SUM(obs_count) as total_observations
    FROM species_h3
    GROUP BY h3
  )
  SELECT 
    h3,
    species_richness,
    total_observations
  FROM with_richness
  WHERE species_richness >= 5
"

url <- "http://localhost:8000/tiles/7/64/85.h3t"
params <- list(
  db = "s3://marine-obs/observations.parquet",
  sql = sql_query,
  properties = "species_richness,total_observations"
)
```

## Response Format

The API returns data in the h3t format:

```json
{
  "type": "FeatureCollection",
  "tileInfo": {
    "z": 6,
    "x": 20,
    "y": 30
  },
  "features": [
    {
      "type": "Feature",
      "h3": "862a1070fffffff",
      "properties": {
        "species_count": 42,
        "avg_temperature": 18.5
      }
    }
  ]
}
```

## Visualization Examples

### MapLibre GL JS Viewer

Complete interactive HTML viewer with h3j-h3t plugin integration:

```bash
# 1. Start the API
Rscript run_h3_api.R

# 2. Create sample data
Rscript test_h3_api.R

# 3. Open the viewer
open maplibre_h3t_viewer.html
```

**Features:**
- Dynamic query builder with presets
- Real-time layer updates
- Interactive popups
- Color-coded legend
- Custom SQL support

See `VISUALIZATION_EXAMPLES.md` for detailed MapLibre examples.

### R Shiny with mapgl

Interactive Shiny application using the custom `add_h3t_source()` function:

```r
# Run the Shiny app
shiny::runApp("shiny_h3t_viewer.R")
```

**Features:**
- Multiple query presets (species richness, temperature, depth)
- Dynamic styling controls
- H3 resolution slider
- Color scheme selection
- Seasonal analysis

**Using `add_h3t_source()` in your own Shiny apps:**

```r
library(mapgl)
source("add_h3t_source.R")

mapgl::maplibre(
  style = basemap_style("carto-positron"),
  center = c(-70, 40),
  zoom = 6
) |>
  add_h3t_source(
    source_id = "marine-data",
    url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
    query_params = list(
      db = "/data/marine.duckdb",
      sql = "SELECT h3, species_count FROM observations",
      properties = "species_count"
    )
  ) |>
  add_fill_layer(
    source = "marine-data",
    fill_color = interpolate(
      column = "species_count",
      values = c(1, 5, 10, 20),
      stops = c("#fee5d9", "#fcae91", "#fb6a4a", "#cb181d")
    ),
    fill_opacity = 0.7
  )
```

See `VISUALIZATION_EXAMPLES.md` for complete Shiny patterns including:
- Time series animations
- Split-screen comparisons
- Multi-layer toggles
- Integrated dashboards

## Integration with Mapping Libraries

### Leaflet (R)

```r
library(leaflet)
library(httr)
library(jsonlite)

# Custom tile layer that fetches H3 data
fetch_h3_tile <- function(z, x, y) {
  url <- sprintf("http://localhost:8000/tiles/%d/%d/%d.h3t", z, x, y)
  response <- GET(url, query = list(
    db = "/data/marine.duckdb",
    sql = "SELECT h3, species_count FROM observations",
    properties = "species_count"
  ))
  
  content(response, "parsed")
}

# Use in visualization
leaflet() %>% 
  addTiles() %>%
  setView(lng = -70, lat = 42, zoom = 8)
  # Add custom H3 overlay logic here
```

### Deck.gl (JavaScript)

```javascript
import {H3HexagonLayer} from '@deck.gl/geo-layers';

// Fetch H3 tiles
async function fetchH3Tile(z, x, y) {
  const params = new URLSearchParams({
    db: '/data/marine.duckdb',
    sql: 'SELECT h3, value FROM observations',
    properties: 'value'
  });
  
  const response = await fetch(
    `http://localhost:8000/tiles/${z}/${x}/${y}.h3t?${params}`
  );
  
  return response.json();
}

// Create layer
const h3Layer = new H3HexagonLayer({
  id: 'h3-layer',
  data: h3Data.features,
  getHexagon: d => d.h3,
  getFillColor: d => [255, (1 - d.properties.value) * 255, 0],
  getElevation: d => d.properties.value * 1000
});
```

## Performance Considerations

### Indexing

For best performance, ensure your DuckDB tables have appropriate indices:

```sql
-- Create H3 index
CREATE INDEX idx_h3 ON observations(h3_index);

-- For spatial queries
CREATE INDEX idx_spatial ON observations USING GIST (
  ST_Point(longitude, latitude)
);
```

### Tile Caching

Consider implementing a caching layer for frequently accessed tiles:

```r
library(memoise)

# Cache tiles for 1 hour
cached_tile <- memoise(
  function(z, x, y, db, sql) {
    # Your tile fetching logic
  },
  ~timeout(3600)
)
```

### Parallel Processing

For serving multiple tiles simultaneously, use multiple Plumber workers:

```r
library(future)
plan(multisession, workers = 4)

pr |> api_run()
```

## Deployment

### Docker

```dockerfile
FROM rocker/r-ver:4.3

RUN apt-get update && apt-get install -y \
    libcurl4-openssl-dev \
    libssl-dev \
    && rm -rf /var/lib/apt/lists/*

RUN R -e "install.packages(c('plumber', 'duckdb', 'jsonlite', 'h3jsr'))"

COPY plumber.R /app/
WORKDIR /app

EXPOSE 8000
CMD ["Rscript", "-e", "plumber::api('plumber.R')$run(host='0.0.0.0', port=8000)"]
```

Build and run:

```bash
docker build -t h3-tile-api .
docker run -p 8000:8000 -v /path/to/data:/data h3-tile-api
```

### Production Deployment

For production use, consider:

1. **Reverse Proxy**: Use nginx or Caddy
2. **Load Balancing**: Multiple API instances behind a load balancer
3. **Authentication**: Add API key middleware
4. **Rate Limiting**: Implement request throttling
5. **Monitoring**: Add logging and metrics

Example nginx configuration:

```nginx
upstream h3_api {
    server localhost:8001;
    server localhost:8002;
    server localhost:8003;
}

server {
    listen 80;
    server_name h3api.example.com;

    location / {
        proxy_pass http://h3_api;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

## Troubleshooting

### Common Issues

**Issue**: `Error: Database path parameter is required`
- **Solution**: Always include the `db` parameter in your requests

**Issue**: `Error: SQL query parameter is required`
- **Solution**: Include a valid SQL query in the `sql` parameter

**Issue**: Remote files not accessible
- **Solution**: Ensure httpfs extension is loaded and you have proper credentials configured

**Issue**: H3 functions not found
- **Solution**: Install the H3 extension: `INSTALL h3 FROM community; LOAD h3;`

## Advanced Topics

### Custom Authentication

Add authentication middleware:

```r
pr$filter("auth", function(req, res) {
  api_key <- req$HTTP_API_KEY
  
  if (is.null(api_key) || !valid_api_key(api_key)) {
    res$status <- 401
    return(list(error = "Unauthorized"))
  }
  
  plumber::forward()
})
```

### Rate Limiting

```r
library(ratelimitr)

rate_limit <- limit_rate(
  rate(n = 100, period = 60),  # 100 requests per minute
  identity_func = function(req) req$REMOTE_ADDR
)

pr$filter("rate_limit", function(req, res) {
  if (!rate_limit()) {
    res$status <- 429
    return(list(error = "Rate limit exceeded"))
  }
  plumber::forward()
})
```

## License

MIT

## Contributing

Contributions welcome! Please ensure your code follows the existing style and includes tests.

## References

- [Plumber2 Documentation](https://plumber2.posit.co/)
- [h3j-h3t Specification](https://github.com/INSPIDE/h3j-h3t)
- [MapLibre GL JS](https://maplibre.org/maplibre-gl-js-docs/api/)
- [mapgl Package](https://walker-data.com/mapgl/)
- [Uber H3](https://h3geo.org/)
- [DuckDB Spatial Extension](https://duckdb.org/docs/extensions/spatial.html)
- [DuckDB H3 Extension](https://github.com/isaacbrodsky/h3-duckdb)

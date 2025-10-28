# H3 Tile API - Quick Start Guide

## 🚀 Get Started in 3 Steps

### Step 1: Install Dependencies

```r
install.packages(c("plumber", "duckdb", "jsonlite", "h3jsr"))
```

### Step 2: Start the Server

```r
library(plumber2)
pr <- api("plumber.R")
pr |> api_run()
```

Or from command line:
```bash
Rscript plumber.R
```

### Step 3: Make Your First Request

```r
library(httr2)

# Example: Query H3 tiles
response <- request("http://localhost:8000/tiles/6/20/30.h3t") |>
  req_url_query(
    db         = "/path/to/your/data.duckdb",
    sql        = "SELECT h3_cell as h3, species_count FROM observations",
    properties = "species_count"
  ) |>
  req_perform()

data <- resp_body_json(response)
cat("Retrieved", length(data$features), "H3 cells\n")
```

## 📁 Files Included

1. **plumber.R** - Main API implementation
2. **plumber.R** - Startup script with examples
3. **test_h3_api.R** - Test suite with marine ecology examples
4. **README.md** - Comprehensive documentation

## 🧪 Test the API

```bash
# Run the test suite (creates sample data)
Rscript test_h3_api.R
```

Or interactively in R:
```r
source("test_h3_api.R")
run_all_tests()
```

## 🌊 Marine Data Examples

### Species Distribution
```r
sql <- "
  SELECT 
    h3_latlng_to_cell(latitude, longitude, 8) as h3,
    COUNT(*) as obs_count,
    COUNT(DISTINCT species_id) as species_richness
  FROM observations
  GROUP BY h3
"
```

### Environmental Layers
```r
sql <- "
  SELECT 
    h3,
    AVG(temperature) as avg_sst,
    AVG(chlorophyll) as avg_chl,
    AVG(depth) as bathymetry
  FROM environmental_data
  GROUP BY h3
"
```

### Species Habitat Suitability
```r
sql <- "
  WITH habitat_scores AS (
    SELECT 
      h3,
      CASE 
        WHEN temperature BETWEEN 10 AND 15 
         AND depth BETWEEN 20 AND 100 
        THEN 1.0 
        ELSE 0.3 
      END as suitability_score
    FROM environmental_layers
  )
  SELECT h3, AVG(suitability_score) as habitat_quality
  FROM habitat_scores
  GROUP BY h3
"
```

## 🔗 API Endpoints

- **GET** `/tiles/{z}/{x}/{y}.h3t` - Get H3 tiles
- **GET** `/health` - Health check
- **GET** `/bounds/{z}/{x}/{y}` - Get tile bounds (debugging)

## 📊 Visualization Integration

### With Leaflet
```r
library(leaflet)
library(sf)

# Fetch H3 data
h3_data <- get_h3_tile(z = 7, x = 36, y = 48)

# Convert to spatial
h3_indices <- sapply(h3_data$features, function(f) f$h3)
polygons <- h3jsr::cell_to_polygon(h3_indices)

# Map it
leaflet(polygons) %>%
  addTiles() %>%
  addPolygons(
    fillColor = ~colorNumeric("YlOrRd", values)(values),
    weight = 1
  )
```

### With ggplot2 + sf
```r
library(ggplot2)
library(sf)

h3_sf <- st_as_sf(polygons)

ggplot(h3_sf) +
  geom_sf(aes(fill = species_count)) +
  scale_fill_viridis_c() +
  theme_minimal()
```

## 🌐 Remote Data Sources

### S3 Bucket
```r
GET(
  "http://localhost:8000/tiles/7/35/48.h3t",
  query = list(
    db = "s3://my-bucket/marine-data.duckdb",
    sql = "SELECT h3, value FROM species_obs"
  )
)
```

### HTTPS (direct Parquet)
```r
sql <- "
  SELECT 
    h3_latlng_to_cell(lat, lon, 8) as h3,
    species_id
  FROM read_parquet('https://data.example.com/obs.parquet')
"

GET(
  "http://localhost:8000/tiles/6/20/30.h3t",
  query = list(
    db = "https://data.example.com/obs.parquet",
    sql = sql
  )
)
```

## 🔧 Configuration for Your Use Case

### For Species Distribution Modeling
- Use H3 resolution 6-8 for regional analysis
- Include environmental covariates as properties
- Filter by quality flags and temporal windows

### For Real-Time Monitoring Dashboards
- Cache frequently accessed tiles
- Use lower H3 resolutions (4-6) for faster rendering
- Aggregate observations by time windows

### For Detailed Site Analysis
- Use H3 resolution 9-11 for fine-scale patterns
- Include depth, temperature, and other habitat variables
- Join with bathymetry and other environmental layers

## 💡 Tips for Your EcoQuants Work

1. **Index Your Data**: Create H3 indices at multiple resolutions
2. **Precompute Summaries**: Store aggregated metrics in separate tables
3. **Use CTEs**: Build complex queries with Common Table Expressions
4. **Spatial Joins**: Match observations with environmental data
5. **Temporal Windows**: Filter by seasons or specific date ranges

## 📞 Support

For issues or questions:
- Check the comprehensive README.md
- Review test_h3_api.R for working examples
- Refer to DuckDB spatial extension docs
- See H3 documentation at h3geo.org

## 🎯 Next Steps

1. Customize the SQL queries for your specific data schema
2. Add authentication if deploying publicly
3. Implement caching for frequently accessed tiles
4. Set up monitoring and logging
5. Deploy using Docker or your preferred platform

---

**Ready to serve your marine spatial data as beautiful H3 tiles! 🗺️🌊**

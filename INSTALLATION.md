# Installation & Setup Guide

Complete guide for setting up the H3T Tile Server API with visualization components.

## 📦 System Requirements

- **R**: Version 4.2 or higher
- **Operating System**: Linux, macOS, or Windows
- **Memory**: 4GB minimum (8GB recommended for large datasets)
- **Disk Space**: 500MB for packages, plus space for data

## 🔧 Installation Steps

### Step 1: Install R Packages

```r
# Core API packages
install.packages(c(
  "plumber2",      # Modern REST API framework
  "duckdb",        # High-performance database
  "jsonlite",      # JSON handling
  "h3jsr"          # H3 operations in R
))

# Visualization packages (optional)
install.packages(c(
  "mapgl",         # MapLibre integration for R
  "shiny",         # Interactive web apps
  "bslib",         # Bootstrap themes for Shiny
  "htmltools",     # HTML generation
  "plotly"         # Interactive plots (for dashboards)
))

# Testing packages (optional)
install.packages(c(
  "httr2",         # HTTP client
  "testthat"       # Testing framework
))
```

### Step 2: Verify Installation

```r
# Check package versions
packageVersion("plumber2")   # Should be >= 2.0
packageVersion("duckdb")     # Should be >= 0.10
packageVersion("h3jsr")      # Should be >= 1.1
packageVersion("mapgl")      # Should be >= 0.1

# Test DuckDB H3 extension
library(duckdb)
con <- dbConnect(duckdb::duckdb())
dbExecute(con, "INSTALL h3 FROM community;")
dbExecute(con, "LOAD h3;")
dbGetQuery(con, "SELECT h3_latlng_to_cell(40.0, -70.0, 8) as h3;")
dbDisconnect(con, shutdown = TRUE)
# Should return an H3 index like: 882a1070fffffff
```

### Step 3: Download Files

Download all files from the repository or outputs folder:

```
plumber.R              # Main API implementation
plumber.R               # Startup script
test_h3_api.R              # Test suite
add_h3t_source.R           # mapgl extension functions
maplibre_h3t_viewer.html   # MapLibre viewer
shiny_h3t_viewer.R         # Shiny app
README.md                  # Documentation
VISUALIZATION_EXAMPLES.md  # Visualization guide
QUICKSTART.md              # Quick start guide
```

### Step 4: Prepare Your Data (Option A: Use Test Data)

```r
# Create sample database with marine data
source("test_h3_api.R")

# This creates: /tmp/test_marine_data.duckdb
# With ~10,000 observations across the North Atlantic
create_sample_database()
```

### Step 4: Prepare Your Data (Option B: Use Your Own Data)

```r
library(duckdb)
library(h3jsr)

# Connect to DuckDB
con <- dbConnect(duckdb::duckdb(), "/path/to/your/database.duckdb")

# Install extensions
dbExecute(con, "INSTALL spatial;")
dbExecute(con, "LOAD spatial;")
dbExecute(con, "INSTALL h3 FROM community;")
dbExecute(con, "LOAD h3;")

# Example: Import your data from CSV
dbExecute(con, "
  CREATE TABLE observations AS
  SELECT 
    *,
    h3_latlng_to_cell(latitude, longitude, 8) as h3_res8,
    h3_latlng_to_cell(latitude, longitude, 10) as h3_res10
  FROM read_csv_auto('/path/to/your/data.csv')
")

# Create indices for performance
dbExecute(con, "CREATE INDEX idx_h3_res8 ON observations(h3_res8);")
dbExecute(con, "CREATE INDEX idx_h3_res10 ON observations(h3_res10);")

dbDisconnect(con, shutdown = TRUE)
```

### Step 5: Start the API Server

```bash
# Terminal 1: Start the API
Rscript plumber.R

# The server should start on http://localhost:8000
# You'll see: "Starting H3 Tile Server (Plumber2) on http://0.0.0.0:8000"
```

### Step 6: Test the API

```bash
# Terminal 2: Test health endpoint
curl http://localhost:8000/health

# Should return: {"status":"ok","timestamp":"2025-10-28T..."}
```

### Step 7: Open Visualizations

**Option A: MapLibre GL JS Viewer**
```bash
# Open the HTML viewer in your browser
open maplibre_h3t_viewer.html
# or
firefox maplibre_h3t_viewer.html
# or
chrome maplibre_h3t_viewer.html
```

**Option B: R Shiny Application**
```r
# In a new R session
shiny::runApp("shiny_h3t_viewer.R")

# App will open at http://localhost:3838 (or similar)
```

## 🧪 Testing the Installation

### Quick Test

```r
# Run all tests
source("test_h3_api.R")
run_all_tests()

# You should see:
# ✓ Health check passed
# ✓ Bounds calculated correctly
# ✓ Sample database created
# ✓ All query types working
```

### Manual API Test

```r
library(httr2)

# Test a tile request
response <- request("http://localhost:8000/tiles/6/18/24.h3t") |>
  req_url_query(
    db         = "/tmp/test_marine_data.duckdb",
    sql        = "SELECT h3_res8 as h3, COUNT(*) as count FROM observations GROUP BY h3_res8",
    properties = "count"
  ) |>
  req_perform()

# Check response
resp_status(response)  # Should be 200
data <- resp_body_json(response)
length(data$features)   # Should show number of H3 cells returned
```

## 🐳 Docker Installation (Optional)

### Build Docker Image

```bash
# Create Dockerfile (content is in plumber.R)
docker build -t h3-tile-api .
```

### Run in Docker

```bash
# Run with sample data
docker run -p 8000:8000 h3-tile-api

# Run with your own data mounted
docker run -p 8000:8000 \
  -v /path/to/your/data:/data \
  h3-tile-api
```

### Docker Compose (Recommended)

Create `docker-compose.yml`:

```yaml
version: '3.8'

services:
  h3-api:
    build: .
    ports:
      - "8000:8000"
    volumes:
      - ./data:/data
      - ./cache:/cache
    environment:
      - DB_PATH=/data/marine.duckdb
    restart: unless-stopped
    
  shiny-app:
    build:
      context: .
      dockerfile: Dockerfile.shiny
    ports:
      - "3838:3838"
    depends_on:
      - h3-api
    environment:
      - API_URL=http://h3-api:8000
```

Run with:
```bash
docker-compose up -d
```

## 🔍 Troubleshooting

### Problem: Package Installation Fails

**Solution:**
```r
# Try installing from source
install.packages("plumber2", type = "source")

# Or use pak for better dependency resolution
install.packages("pak")
pak::pkg_install("plumber2")
```

### Problem: DuckDB H3 Extension Not Loading

**Solution:**
```r
# Manually install the extension
library(duckdb)
con <- dbConnect(duckdb::duckdb())

# Check available extensions
dbGetQuery(con, "SELECT * FROM duckdb_extensions();")

# Force install from community repo
dbExecute(con, "SET custom_extension_repository='http://extensions.duckdb.org';")
dbExecute(con, "INSTALL h3 FROM community;")
dbExecute(con, "LOAD h3;")
```

### Problem: API Returns 500 Errors

**Check logs:**
```r
# Run with verbose logging
library(plumber2)
pr <- api("plumber.R")
pr$run(host = "0.0.0.0", port = 8000, debug = TRUE)
```

**Common issues:**
1. Database path is incorrect
2. SQL query has syntax errors
3. H3 column name doesn't match parameter
4. DuckDB extensions not loaded

### Problem: MapLibre Viewer Shows No Data

**Checklist:**
1. ✅ API is running (check http://localhost:8000/health)
2. ✅ Database path is correct in the HTML form
3. ✅ SQL query returns results when run directly
4. ✅ Browser console shows no CORS errors (F12 → Console)

**Debug in browser console:**
```javascript
// Check if tiles are being requested
map.on('dataloading', (e) => console.log('Loading:', e.sourceId));
map.on('data', (e) => console.log('Data loaded:', e.sourceId));
map.on('error', (e) => console.error('Error:', e));
```

### Problem: Shiny App Won't Start

**Solution:**
```r
# Check if port is already in use
# Try different port
runApp("shiny_h3t_viewer.R", port = 3839)

# Check if mapgl is properly installed
library(mapgl)
maplibre()  # Should create a basic map

# Source the add_h3t_source.R file
source("add_h3t_source.R")
```

### Problem: Slow Performance

**Optimizations:**

1. **Add Database Indices**
```r
con <- dbConnect(duckdb::duckdb(), "your_db.duckdb")
dbExecute(con, "CREATE INDEX idx_h3 ON your_table(h3_column);")
```

2. **Use Appropriate H3 Resolution**
```r
# Lower resolution = fewer cells = faster
# Resolution 6: ~40,000 cells globally
# Resolution 8: ~691,000 cells globally
# Resolution 10: ~4.2M cells globally
```

3. **Limit Tile Zoom Levels**
```r
add_h3t_source(
  ...,
  minzoom = 4,   # Don't serve at very low zooms
  maxzoom = 10   # Don't serve at very high zooms
)
```

4. **Precompute Aggregations**
```r
# Create materialized summary tables
dbExecute(con, "
  CREATE TABLE h3_summary AS
  SELECT 
    h3_res8,
    COUNT(*) as obs_count,
    COUNT(DISTINCT species_id) as richness
  FROM observations
  GROUP BY h3_res8
")
```

## 🎯 Next Steps

1. **Customize for Your Data**
   - Update SQL queries in `shiny_h3t_viewer.R`
   - Modify color schemes
   - Add your own query presets

2. **Deploy to Production**
   - Set up nginx reverse proxy
   - Add authentication
   - Implement caching
   - Use Docker Compose

3. **Extend Functionality**
   - Add more visualization types
   - Create custom analysis tools
   - Integrate with other data sources
   - Build custom Shiny dashboards

## 📚 Additional Resources

- [Plumber2 Documentation](https://plumber2.posit.co/)
- [DuckDB Documentation](https://duckdb.org/docs/)
- [H3 Documentation](https://h3geo.org/docs/)
- [MapLibre GL JS Docs](https://maplibre.org/maplibre-gl-js-docs/api/)
- [mapgl Package Docs](https://walker-data.com/mapgl/)

## 💬 Getting Help

If you encounter issues:

1. Check this troubleshooting guide
2. Review the VISUALIZATION_EXAMPLES.md for patterns
3. Check the test_h3_api.R for working examples
4. Review API logs for error messages
5. Verify database schema matches SQL queries

## ✅ Installation Checklist

- [ ] R 4.2+ installed
- [ ] Core packages installed (plumber2, duckdb, h3jsr)
- [ ] Visualization packages installed (mapgl, shiny)
- [ ] DuckDB H3 extension working
- [ ] Sample database created or own data prepared
- [ ] API starts without errors
- [ ] Health endpoint responds
- [ ] MapLibre viewer opens and shows data
- [ ] Shiny app starts and renders map
- [ ] Test suite passes

Once all items are checked, you're ready to start building!

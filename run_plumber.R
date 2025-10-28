#!/usr/bin/env Rscript

# H3 Tile API - Usage Examples (Plumber2)
# ============================================

library(plumber2)

# ============================================
# Starting the API Server
# ============================================

# Run this file to start the server:
# Rscript plumber.R

# Or run interactively:
# pa <- api("plumber.R")
# pa |> api_run()

# ============================================
# Example Usage Scenarios
# ============================================

# Example 1: Query H3 cells from a local DuckDB file
# --------------------------------------------
# GET http://localhost:8000/tiles/5/10/12.h3t?db=/path/to/data.duckdb&sql=SELECT h3_index as h3, value FROM species_data

# Example 2: Query from a remote Parquet file
# --------------------------------------------
# GET http://localhost:8000/tiles/8/50/75.h3t?db=https://example.com/data.parquet&sql=SELECT h3_cell as h3, species_count FROM read_parquet('https://example.com/data.parquet')&h3_col=h3_cell

# Example 3: Include additional properties
# --------------------------------------------
# GET http://localhost:8000/tiles/6/20/30.h3t?db=/data/marine.duckdb&sql=SELECT h3, species_name, observation_count FROM observations&properties=species_name,observation_count

# Example 4: Aggregate to specific H3 resolution
# --------------------------------------------
# GET http://localhost:8000/tiles/5/10/12.h3t?db=/data/points.duckdb&sql=SELECT h3_latlng_to_cell(lat, lon, 10) as h3, count(*) as cnt FROM points GROUP BY h3&h3_resolution=6

# Example 5: Complex SQL with spatial operations
# --------------------------------------------
sql_query <- "
  SELECT
    h3_latlng_to_cell(latitude, longitude, 8) as h3,
    COUNT(*) as observation_count,
    AVG(temperature) as avg_temp,
    species
  FROM
    read_parquet('s3://mybucket/marine_obs.parquet')
  WHERE
    date BETWEEN '2024-01-01' AND '2024-12-31'
  GROUP BY
    h3, species
"
# URL encode the SQL and use:
# GET http://localhost:8000/tiles/7/35/48.h3t?db=s3://mybucket/marine_obs.parquet&sql=<encoded_sql>&properties=observation_count,avg_temp,species

# ============================================
# Example: Start Server
# ============================================

if (!interactive()) {
  pa <- plumber2::api(
    "plumber.R") # default: host = "127.0.0.1", port = 8080

  # CORS is now built into the endpoint handlers
  # Additional global filters can be added here if needed

  # Run server
  cat("Starting H3 Tile Server (Plumber2) on http://127.0.0.1:8080\n")
  cat("Health check: http://127.0.0.1:8080/health\n")
  cat("API docs: http://127.0.0.1:8080/__docs__/\n")
  api_run(pa)

  # Stop the server
  # api_stop(pa)

}

# ============================================
# Example Client Code (R)
# ============================================

example_client <- function() {
  library(httr2)

  # Example: Fetch H3 tiles
  base_url <- "http://localhost:8000"

  # Build request
  z <- 6
  x <- 20
  y <- 30

  response <- request(sprintf("%s/tiles/%d/%d/%d.h3t", base_url, z, x, y)) |>
    req_url_query(
      db         = "/path/to/data.duckdb",
      sql        = "SELECT h3_index as h3, value FROM my_table",
      properties = "value"
    ) |>
    req_perform()

  # Parse response
  if (resp_status(response) == 200) {
    h3_data <- resp_body_json(response)

    cat("Received", length(h3_data$features), "H3 cells\n")
    cat("Tile:", h3_data$tileInfo$z, h3_data$tileInfo$x, h3_data$tileInfo$y, "\n")

    # Extract H3 indices
    h3_indices <- sapply(h3_data$features, function(f) f$h3)

    return(h3_data)
  } else {
    stop("Request failed: ", resp_status(response))
  }
}

# ============================================
# Example Client Code (Python)
# ============================================

python_example <- '
import requests
import json

# Fetch H3 tiles
base_url = "http://localhost:8000"
z, x, y = 6, 20, 30

params = {
    "db": "/path/to/data.duckdb",
    "sql": "SELECT h3_index as h3, value FROM my_table",
    "properties": "value"
}

response = requests.get(
    f"{base_url}/tiles/{z}/{x}/{y}.h3t",
    params=params
)

if response.status_code == 200:
    h3_data = response.json()
    print(f"Received {len(h3_data[\\'features\\'])} H3 cells")

    # Extract H3 indices
    h3_indices = [f["h3"] for f in h3_data["features"]]
else:
    print(f"Request failed: {response.status_code}")
'

# ============================================
# Docker Deployment Example
# ============================================

dockerfile_content <- '
FROM rocker/r-ver:4.4

# Install system dependencies
RUN apt-get update && apt-get install -y \\
    libcurl4-openssl-dev \\
    libssl-dev \\
    libxml2-dev \\
    && rm -rf /var/lib/apt/lists/*

# Install R packages
RUN R -e "install.packages(c(\\'plumber2\\', \\'duckdb\\', \\'jsonlite\\', \\'h3jsr\\'))"

# Copy API file
COPY plumber.R /app/plumber.R
COPY plumber.R /app/plumber.R

WORKDIR /app

# Expose port
EXPOSE 8080

# Run the API
CMD ["Rscript", "plumber.R"]
'

cat("\n=== Docker Deployment ===\n")
cat("Save this Dockerfile and build with:\n")
cat("docker build -t h3-tile-api .\n")
cat("docker run -p 8000:8000 -v /path/to/data:/data h3-tile-api\n\n")

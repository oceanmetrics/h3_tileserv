# H3 Tile API - Test & Example Scripts
# Marine Ecology Use Cases

library(httr2)
library(jsonlite)
library(duckdb)

# Configuration
BASE_URL <- "http://localhost:8080"

# ============================================
# Helper Functions
# ============================================

test_endpoint <- function(endpoint, params = NULL, expected_status = 200) {
  cat("\n", strrep("=", 60), "\n")
  cat("Testing:", endpoint, "\n")
  cat(strrep("=", 60), "\n")

  req <- request(paste0(BASE_URL, endpoint))
  if (!is.null(params))
    req <- req_url_query(req, !!!params)

  browser()
  response <- req_perform(req)

  status <- resp_status(response)
  cat("Status:", status, ifelse(status == expected_status, "✓", "✗"), "\n")

  content_data <- resp_body_string(response)
  parsed <- fromJSON(content_data)

  if (status == 200 && "features" %in% names(parsed)) {
    cat("Features returned:", length(parsed$features), "\n")
    if (length(parsed$features) > 0) {
      cat("Sample H3:", parsed$features[[1]]$h3, "\n")
      if (!is.null(parsed$features[[1]]$properties)) {
        cat("Properties:", paste(names(parsed$features[[1]]$properties), collapse = ", "), "\n")
      }
    }
  }

  return(parsed)
}

# ============================================
# Test 1: Health Check
# ============================================

test_health <- function() {
  result <- test_endpoint("/health")
  cat("Server status:", result$status, "\n")
  return(invisible(result))
}

# ============================================
# Test 2: Tile Bounds Calculation
# ============================================

test_bounds <- function() {
  # Test various zoom levels
  tiles <- list(
    list(z = 0, x = 0, y = 0),    # World
    list(z = 5, x = 10, y = 12),  # Regional
    list(z = 8, x = 50, y = 75),  # Local
    list(z = 12, x = 1000, y = 1500) # Detailed
  )

  for (tile in tiles) {
    result <- test_endpoint(
      sprintf("/bounds/%d/%d/%d", tile$z, tile$x, tile$y)
    )

    cat(sprintf(
      "Bounds [%.4f, %.4f] to [%.4f, %.4f]\n",
      result$bounds$xmin, result$bounds$ymin,
      result$bounds$xmax, result$bounds$ymax
    ))
  }
}

# ============================================
# Test 3: Create Sample DuckDB Database
# ============================================

create_sample_database <- function(db_path = "/tmp/test_marine_data.duckdb") {
  cat("\n", strrep("=", 60), "\n")
  cat("Creating sample database:", db_path, "\n")
  cat(strrep("=", 60), "\n")

  con <- dbConnect(duckdb::duckdb(), dbdir = db_path)

  # Load extensions
  dbExecute(con, "INSTALL spatial;")
  dbExecute(con, "LOAD spatial;")
  dbExecute(con, "INSTALL h3 FROM community;")
  dbExecute(con, "LOAD h3;")

  # Create sample marine species observation data
  # Focus on North Atlantic (around 40°N, -70°W)
  set.seed(42)
  n_obs <- 10000

  observations <- data.frame(
    obs_id = 1:n_obs,
    latitude = rnorm(n_obs, mean = 40, sd = 3),
    longitude = rnorm(n_obs, mean = -70, sd = 5),
    species_id = sample(c("SPPX001", "SPPX002", "SPPX003", "SPPX004"), n_obs, replace = TRUE),
    species_name = sample(
      c("Atlantic Cod", "Humpback Whale", "Harbor Seal", "Atlantic Salmon"),
      n_obs,
      replace = TRUE
    ),
    temperature = rnorm(n_obs, mean = 12, sd = 4),
    depth_m = abs(rnorm(n_obs, mean = 50, sd = 30)),
    observation_date = sample(
      seq(as.Date("2024-01-01"), as.Date("2024-12-31"), by = "day"),
      n_obs,
      replace = TRUE
    ),
    quality_flag = sample(c("VALIDATED", "PENDING", "REJECTED"), n_obs,
                          replace = TRUE, prob = c(0.7, 0.2, 0.1))
  )

  # Add H3 indices at multiple resolutions
  observations$h3_res6 <- h3jsr::point_to_cell(
    observations[, c("longitude", "latitude")],
    res = 6
  )
  observations$h3_res8 <- h3jsr::point_to_cell(
    observations[, c("longitude", "latitude")],
    res = 8
  )
  observations$h3_res10 <- h3jsr::point_to_cell(
    observations[, c("longitude", "latitude")],
    res = 10
  )

  # Write to DuckDB
  dbWriteTable(con, "observations", observations, overwrite = TRUE)

  # Create indices
  dbExecute(con, "CREATE INDEX idx_h3_res8 ON observations(h3_res8);")
  dbExecute(con, "CREATE INDEX idx_species ON observations(species_id);")
  dbExecute(con, "CREATE INDEX idx_date ON observations(observation_date);")

  # Create a summary table
  dbExecute(con, "
    CREATE TABLE species_richness AS
    SELECT
      h3_res8 as h3,
      COUNT(DISTINCT species_id) as species_richness,
      COUNT(*) as total_observations,
      AVG(temperature) as avg_temperature,
      AVG(depth_m) as avg_depth
    FROM observations
    WHERE quality_flag = 'VALIDATED'
    GROUP BY h3_res8;
  ")

  dbExecute(con, "CREATE INDEX idx_richness_h3 ON species_richness(h3);")

  # Show stats
  stats <- dbGetQuery(con, "
    SELECT
      COUNT(*) as total_obs,
      COUNT(DISTINCT h3_res8) as unique_h3_cells,
      COUNT(DISTINCT species_id) as unique_species
    FROM observations
  ")

  cat("\nDatabase Statistics:\n")
  cat("Total observations:", stats$total_obs, "\n")
  cat("Unique H3 cells (res 8):", stats$unique_h3_cells, "\n")
  cat("Unique species:", stats$unique_species, "\n")

  dbDisconnect(con, shutdown = TRUE)

  return(db_path)
}

# ============================================
# Test 4: Query H3 Tiles - Basic
# ============================================

test_basic_h3_query <- function(db_path) {
  # Tile covering part of North Atlantic
  z <- 6
  x <- 18  # Roughly -70°W
  y <- 24  # Roughly 40°N

  sql_query <- "SELECT h3_res8 as h3 FROM observations WHERE quality_flag = 'VALIDATED'"

  result <- test_endpoint(
    sprintf("/tiles/%d/%d/%d.h3t", z, x, y),
    params = list(
      db = db_path,
      sql = sql_query,
      h3_col = "h3"
    )
  )

  return(result)
}

# ============================================
# Test 5: Query with Properties
# ============================================

test_properties_query <- function(db_path) {
  z <- 7
  x <- 36
  y <- 48

  sql_query <- "
    SELECT
      h3_res8 as h3,
      COUNT(*) as obs_count,
      COUNT(DISTINCT species_id) as species_count,
      AVG(temperature) as avg_temp,
      AVG(depth_m) as avg_depth
    FROM observations
    WHERE quality_flag = 'VALIDATED'
    GROUP BY h3_res8
    HAVING COUNT(*) >= 5
  "

  result <- test_endpoint(
    sprintf("/tiles/%d/%d/%d.h3t", z, x, y),
    params = list(
      db = db_path,
      sql = sql_query,
      h3_col = "h3",
      properties = "obs_count,species_count,avg_temp,avg_depth"
    )
  )

  if (!is.null(result$features) && length(result$features) > 0) {
    cat("\nSample feature properties:\n")
    print(result$features[[1]]$properties)
  }

  return(result)
}

# ============================================
# Test 6: Species-Specific Query
# ============================================

test_species_query <- function(db_path, species = "Atlantic Cod") {
  z <- 6
  x <- 18
  y <- 24

  sql_query <- sprintf("
    SELECT
      h3_res8 as h3,
      species_name,
      COUNT(*) as observation_count,
      AVG(temperature) as avg_temp,
      MIN(depth_m) as min_depth,
      MAX(depth_m) as max_depth
    FROM observations
    WHERE quality_flag = 'VALIDATED'
      AND species_name = '%s'
    GROUP BY h3_res8, species_name
  ", species)

  result <- test_endpoint(
    sprintf("/tiles/%d/%d/%d.h3t", z, x, y),
    params = list(
      db = db_path,
      sql = sql_query,
      h3_col = "h3",
      properties = "species_name,observation_count,avg_temp,min_depth,max_depth"
    )
  )

  return(result)
}

# ============================================
# Test 7: Temporal Query (Seasonal)
# ============================================

test_seasonal_query <- function(db_path, season = "summer") {
  z <- 7
  x <- 36
  y <- 48

  # Define season date ranges
  season_dates <- list(
    winter = c("2024-12-01", "2024-02-28"),
    spring = c("2024-03-01", "2024-05-31"),
    summer = c("2024-06-01", "2024-08-31"),
    fall = c("2024-09-01", "2024-11-30")
  )

  dates <- season_dates[[season]]

  sql_query <- sprintf("
    SELECT
      h3_res8 as h3,
      '%s' as season,
      COUNT(*) as obs_count,
      COUNT(DISTINCT species_id) as species_richness,
      AVG(temperature) as avg_temp
    FROM observations
    WHERE quality_flag = 'VALIDATED'
      AND observation_date BETWEEN '%s' AND '%s'
    GROUP BY h3_res8
  ", season, dates[1], dates[2])

  result <- test_endpoint(
    sprintf("/tiles/%d/%d/%d.h3t", z, x, y),
    params = list(
      db = db_path,
      sql = sql_query,
      h3_col = "h3",
      properties = "season,obs_count,species_richness,avg_temp"
    )
  )

  return(result)
}

# ============================================
# Test 8: H3 Resolution Aggregation
# ============================================

test_resolution_aggregation <- function(db_path) {
  z <- 5
  x <- 9
  y <- 12

  # Query at high resolution, aggregate to lower
  sql_query <- "
    SELECT
      h3_res10 as h3,
      COUNT(*) as obs_count
    FROM observations
    WHERE quality_flag = 'VALIDATED'
    GROUP BY h3_res10
  "

  result <- test_endpoint(
    sprintf("/tiles/%d/%d/%d.h3t", z, x, y),
    params = list(
      db = db_path,
      sql = sql_query,
      h3_col = "h3",
      h3_resolution = 6,  # Aggregate to resolution 6
      properties = "obs_count"
    )
  )

  return(result)
}

# ============================================
# Test 9: Complex Multi-Table Query
# ============================================

test_complex_query <- function(db_path) {
  z <- 7
  x <- 36
  y <- 48

  sql_query <- "
    WITH recent_obs AS (
      SELECT
        h3_res8,
        species_id,
        temperature,
        depth_m
      FROM observations
      WHERE quality_flag = 'VALIDATED'
        AND observation_date >= '2024-10-01'
    ),
    cell_metrics AS (
      SELECT
        h3_res8,
        COUNT(DISTINCT species_id) as recent_species_count,
        COUNT(*) as recent_obs_count,
        AVG(temperature) as recent_avg_temp,
        AVG(depth_m) as recent_avg_depth
      FROM recent_obs
      GROUP BY h3_res8
    )
    SELECT
      cm.h3_res8 as h3,
      cm.recent_species_count,
      cm.recent_obs_count,
      cm.recent_avg_temp,
      sr.species_richness as historical_species_richness,
      sr.avg_temperature as historical_avg_temp
    FROM cell_metrics cm
    LEFT JOIN species_richness sr ON cm.h3_res8 = sr.h3
    WHERE cm.recent_species_count >= 2
  "

  result <- test_endpoint(
    sprintf("/tiles/%d/%d/%d.h3t", z, x, y),
    params = list(
      db = db_path,
      sql = sql_query,
      h3_col = "h3",
      properties = paste(
        "recent_species_count,recent_obs_count,recent_avg_temp",
        "historical_species_richness,historical_avg_temp",
        sep = ","
      )
    )
  )

  return(result)
}

# ============================================
# Run All Tests
# ============================================

run_all_tests <- function() {
  cat("\n")
  cat(strrep("#", 60), "\n")
  cat("# H3 Tile API - Comprehensive Test Suite\n")
  cat(strrep("#", 60), "\n")

  # Test 1: Health check
  cat("\n>>> TEST 1: Health Check\n")
  test_health()

  # Test 2: Bounds calculation
  cat("\n>>> TEST 2: Tile Bounds Calculation\n")
  test_bounds()

  # Create sample database
  cat("\n>>> SETUP: Creating Sample Database\n")
  db_path <- create_sample_database()

  # Test 3: Basic H3 query
  cat("\n>>> TEST 3: Basic H3 Query\n")
  test_basic_h3_query(db_path)

  # Test 4: Query with properties
  cat("\n>>> TEST 4: Query with Properties\n")
  test_properties_query(db_path)

  # Test 5: Species-specific query
  cat("\n>>> TEST 5: Species-Specific Query\n")
  test_species_query(db_path, "Atlantic Cod")

  # Test 6: Seasonal query
  cat("\n>>> TEST 6: Seasonal Query (Summer)\n")
  test_seasonal_query(db_path, "summer")

  # Test 7: Resolution aggregation
  cat("\n>>> TEST 7: H3 Resolution Aggregation\n")
  test_resolution_aggregation(db_path)

  # Test 8: Complex query
  cat("\n>>> TEST 8: Complex Multi-Table Query\n")
  test_complex_query(db_path)

  cat("\n")
  cat(strrep("#", 60), "\n")
  cat("# All tests completed!\n")
  cat("# Database saved at:", db_path, "\n")
  cat(strrep("#", 60), "\n")
  cat("\n")
}

# ============================================
# Main Execution
# ============================================

if (!interactive()) {
  # Run all tests when script is executed
  run_all_tests()
} else {
  cat("\n=== H3 Tile API Test Suite ===\n")
  cat("Run run_all_tests() to execute all tests\n")
  cat("Or run individual test functions:\n")
  cat("  - test_health()\n")
  cat("  - test_bounds()\n")
  cat("  - create_sample_database()\n")
  cat("  - test_basic_h3_query(db_path)\n")
  cat("  - test_properties_query(db_path)\n")
  cat("  - test_species_query(db_path, 'Atlantic Cod')\n")
  cat("  - test_seasonal_query(db_path, 'summer')\n")
  cat("  - test_resolution_aggregation(db_path)\n")
  cat("  - test_complex_query(db_path)\n\n")
}

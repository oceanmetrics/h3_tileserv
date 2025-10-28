#@plumber
#title: H3 Tile Server API
#description: Serves H3 hexagon identifiers as vector tiles from DuckDB
#list()

library(plumber2)
library(duckdb)
library(jsonlite)
library(h3jsr)  # For H3 operations if needed

# Helper function to convert tile coordinates to geographic bounds
tile_to_bbox <- function(z, x, y) {
  n <- 2^z

  # Calculate longitude
  lon_min <- (x / n) * 360 - 180
  lon_max <- ((x + 1) / n) * 360 - 180

  # Calculate latitude
  lat_rad_max <- atan(sinh(pi * (1 - 2 * y / n)))
  lat_rad_min <- atan(sinh(pi * (1 - 2 * (y + 1) / n)))

  lat_min <- lat_rad_min * 180 / pi
  lat_max <- lat_rad_max * 180 / pi

  list(
    xmin = lon_min,
    ymin = lat_min,
    xmax = lon_max,
    ymax = lat_max
  )
}

# Helper function to create DuckDB connection
get_duckdb_connection <- function(db_path) {
  if (grepl("^(http://|https://|s3://|gs://|r2://)", db_path)) {
    # Remote file
    con <- dbConnect(duckdb::duckdb())
    # Enable httpfs for remote access
    DBI::dbExecute(con, "INSTALL httpfs;")
    DBI::dbExecute(con, "LOAD httpfs;")
    # Enable spatial extension
    DBI::dbExecute(con, "INSTALL spatial;")
    DBI::dbExecute(con, "LOAD spatial;")
    # Enable h3 extension
    DBI::dbExecute(con, "INSTALL h3 FROM community;")
    DBI::dbExecute(con, "LOAD h3;")
  } else {
    # Local file
    con <- dbConnect(duckdb::duckdb(), dbdir = db_path, read_only = TRUE)
    # Enable spatial extension
    DBI::dbExecute(con, "INSTALL spatial;")
    DBI::dbExecute(con, "LOAD spatial;")
    # Enable h3 extension
    DBI::dbExecute(con, "INSTALL h3 FROM community;")
    DBI::dbExecute(con, "LOAD h3;")
  }

  return(con)
}

# Helper function to format response as h3t
format_h3t_response <- function(h3_data, z, x, y, properties = NULL) {
  # h3t format based on https://github.com/INSPIDE/h3j-h3t
  response <- list(
    type = "FeatureCollection",
    tileInfo = list(
      z = as.integer(z),
      x = as.integer(x),
      y = as.integer(y)
    ),
    features = lapply(seq_len(nrow(h3_data)), function(i) {
      feature <- list(
        type = "Feature",
        h3 = h3_data$h3[i]
      )

      # Add properties if available
      if (!is.null(properties) && length(properties) > 0) {
        prop_list <- list()
        for (prop in properties) {
          if (prop %in% names(h3_data)) {
            prop_list[[prop]] <- h3_data[[prop]][i]
          }
        }
        if (length(prop_list) > 0) {
          feature$properties <- prop_list
        }
      }

      feature
    })
  )

  return(response)
}
# /tiles/{z}/{x}/{y}.h3t ----
#* Get H3 hexagons for a specific tile
#* @get /tiles/<z:int>/<x:int>/<y:int>.h3t
#* @response 200 H3 tile data in h3t format
#* @response 400 Invalid request parameters
#* @response 500 Server error
#* @tag tiles
function(req, res, z, x, y, db = NULL, sql = NULL, h3_col = "h3", properties = "", h3_resolution = NULL) {
  # Set CORS headers
  res$setHeader("Access-Control-Allow-Origin", "*")
  res$setHeader("Access-Control-Allow-Methods", "GET, OPTIONS")
  res$setHeader("Access-Control-Allow-Headers", "Content-Type")
  res$setHeader("Content-Type", "application/json")

  tryCatch({
    # Validate inputs
    z <- as.integer(z)
    x <- as.integer(x)
    y <- as.integer(y)

    if (is.na(z) || is.na(x) || is.na(y)) {
      res$status <- 400
      return(list(error = TRUE, message = "Invalid tile coordinates"))
    }

    if (is.null(db) || db == "") {
      res$status <- 400
      return(list(error = TRUE, message = "Database path (db) parameter is required"))
    }

    if (is.null(sql) || sql == "") {
      res$status <- 400
      return(list(error = TRUE, message = "SQL query parameter is required"))
    }

    # Get tile bounds
    bbox <- tile_to_bbox(z, x, y)

    # Connect to DuckDB
    con <- get_duckdb_connection(db)
    on.exit(dbDisconnect(con, shutdown = TRUE))

    # Parse properties
    prop_cols <- if (properties != "") {
      trimws(strsplit(properties, ",")[[1]])
    } else {
      character(0)
    }

    # Build the query
    # Wrap the user query in a spatial filter
    # Assumes the query returns H3 cells and we'll filter them spatially
    full_query <- sprintf("
      WITH user_data AS (%s)
      SELECT * FROM user_data
      WHERE h3_cell_to_lat(%s) BETWEEN %f AND %f
        AND h3_cell_to_lng(%s) BETWEEN %f AND %f
    ",
      sql,
      h3_col, bbox$ymin, bbox$ymax,
      h3_col, bbox$xmin, bbox$xmax
    )

    # Apply H3 resolution filter if specified
    if (!is.null(h3_resolution) && h3_resolution != "") {
      h3_res <- as.integer(h3_resolution)
      full_query <- sprintf("
        WITH filtered_data AS (%s)
        SELECT
          CASE
            WHEN h3_get_resolution(%s) = %d THEN %s
            ELSE h3_cell_to_parent(%s, %d)
          END as h3,
          %s
        FROM filtered_data
      ",
        full_query,
        h3_col, h3_res, h3_col,
        h3_col, h3_res,
        if (length(prop_cols) > 0) paste(prop_cols, collapse = ", ") else "*"
      )
    }

    # Execute query
    result <- dbGetQuery(con, full_query)

    # Check if we have results
    if (nrow(result) == 0) {
      return(list(
        type = "FeatureCollection",
        tileInfo = list(z = z, x = x, y = y),
        features = list()
      ))
    }

    # Rename h3 column if needed
    if (h3_col != "h3" && h3_col %in% names(result)) {
      names(result)[names(result) == h3_col] <- "h3"
    }

    # Format and return response
    format_h3t_response(result, z, x, y, prop_cols)

  }, error = function(e) {
    res$status <- 500
    list(
      error = TRUE,
      message = as.character(e$message),
      tile = list(z = z, x = x, y = y)
    )
  })
}

#* Handle OPTIONS requests for CORS
#* @options /tiles/<z:int>/<x:int>/<y:int>.h3t
#* @tag tiles
function(req, res) {
  res$setHeader("Access-Control-Allow-Origin", "*")
  res$setHeader("Access-Control-Allow-Methods", "GET, OPTIONS")
  res$setHeader("Access-Control-Allow-Headers", "Content-Type")
  res$status <- 200
  return(list())
}

# /health ----
#* Health check endpoint
#* @get /health
#* @tag system
function(res) {
  # browser()
  # res$setHeader("Content-Type", "application/json")
  list(status = "ok", timestamp = Sys.time())
}

# /bounds/{z}/{x}/{y} ----
#* Get tile bounds for debugging
#* @get /bounds/<z:int>/<x:int>/<y:int>
#* @tag debug
function(res, z, x, y) {
  res$setHeader("Content-Type", "application/json")

  z <- as.integer(z)
  x <- as.integer(x)
  y <- as.integer(y)

  bbox <- tile_to_bbox(z, x, y)
  list(
    tile = list(z = z, x = x, y = y),
    bounds = bbox
  )
}

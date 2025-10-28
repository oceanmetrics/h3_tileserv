# add_h3t_source.R
# Extension function for mapgl to support H3T tile sources

#' Add an H3T vector tile source to a mapgl map
#'
#' This function adds an H3T (H3 Tile) vector source to a MapLibre GL map,
#' similar to add_h3j_source but using the h3t tile format.
#' 
#' @param map A mapgl map object created with `maplibre()` or `mapboxgl()`
#' @param source_id A unique ID for the source
#' @param url The H3T tile URL template with {z}/{x}/{y} placeholders
#' @param query_params Optional list of query parameters (db, sql, properties, etc.)
#' @param minzoom Minimum zoom level (default: 0)
#' @param maxzoom Maximum zoom level (default: 22)
#' @param attribution Optional attribution text
#' 
#' @return The modified map object
#' 
#' @examples
#' \dontrun{
#' library(mapgl)
#' 
#' # Basic usage
#' maplibre(
#'   style = basemap_style("carto-positron"),
#'   center = c(-70, 40),
#'   zoom = 6
#' ) |>
#'   add_h3t_source(
#'     source_id = "species-obs",
#'     url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
#'     query_params = list(
#'       db = "/data/marine.duckdb",
#'       sql = "SELECT h3, species_count FROM observations",
#'       properties = "species_count"
#'     )
#'   ) |>
#'   add_fill_layer(
#'     source = "species-obs",
#'     fill_color = interpolate(
#'       column = "species_count",
#'       values = c(1, 5, 10, 20),
#'       stops = c("#fee5d9", "#fcae91", "#fb6a4a", "#cb181d")
#'     ),
#'     fill_opacity = 0.7
#'   )
#' }
#' 
#' @export
add_h3t_source <- function(map,
                           source_id,
                           url,
                           query_params = NULL,
                           minzoom = 0,
                           maxzoom = 22,
                           attribution = NULL) {
  
  # Validate inputs
  if (!inherits(map, c("maplibre", "mapboxgl"))) {
    stop("map must be a maplibre or mapboxgl object")
  }
  
  if (missing(source_id) || is.null(source_id) || source_id == "") {
    stop("source_id is required")
  }
  
  if (missing(url) || is.null(url) || url == "") {
    stop("url is required")
  }
  
  # Build the full URL with query parameters
  full_url <- url
  
  if (!is.null(query_params) && length(query_params) > 0) {
    # URL encode query parameters
    params_encoded <- vapply(names(query_params), function(name) {
      value <- query_params[[name]]
      if (!is.null(value) && value != "") {
        paste0(name, "=", utils::URLencode(as.character(value), reserved = TRUE))
      } else {
        NULL
      }
    }, character(1))
    
    # Remove NULL entries
    params_encoded <- params_encoded[!vapply(params_encoded, is.null, logical(1))]
    
    if (length(params_encoded) > 0) {
      query_string <- paste(params_encoded, collapse = "&")
      full_url <- paste0(url, "?", query_string)
    }
  }
  
  # Create the source configuration
  source_config <- list(
    type = "vector",
    tiles = list(full_url),
    minzoom = minzoom,
    maxzoom = maxzoom
  )
  
  if (!is.null(attribution)) {
    source_config$attribution <- attribution
  }
  
  # Add the source to the map using mapgl's internal structure
  # This creates a JavaScript call to map.addSource()
  map <- mapgl:::add_source_to_map(
    map = map,
    source_id = source_id,
    source_config = source_config
  )
  
  return(map)
}

#' Add an H3T fill layer to a map
#' 
#' Convenience function to add both source and fill layer in one call
#' 
#' @inheritParams add_h3t_source
#' @param layer_id A unique ID for the layer (defaults to source_id)
#' @param fill_color Fill color expression or value
#' @param fill_opacity Fill opacity (0-1)
#' @param fill_outline_color Outline color
#' @param before_id ID of layer to insert before (for layer ordering)
#' 
#' @return The modified map object
#' 
#' @examples
#' \dontrun{
#' maplibre() |>
#'   add_h3t_fill_layer(
#'     source_id = "obs",
#'     url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
#'     query_params = list(db = "/data/marine.duckdb",
#'                         sql = "SELECT h3, value FROM obs"),
#'     fill_color = list("get", "value"),
#'     fill_opacity = 0.7
#'   )
#' }
#' 
#' @export
add_h3t_fill_layer <- function(map,
                               source_id,
                               url,
                               query_params = NULL,
                               layer_id = NULL,
                               fill_color = "#3388ff",
                               fill_opacity = 0.7,
                               fill_outline_color = "#ffffff",
                               minzoom = 0,
                               maxzoom = 22,
                               attribution = NULL,
                               before_id = NULL) {
  
  # Add the source
  map <- add_h3t_source(
    map = map,
    source_id = source_id,
    url = url,
    query_params = query_params,
    minzoom = minzoom,
    maxzoom = maxzoom,
    attribution = attribution
  )
  
  # Set layer ID
  if (is.null(layer_id)) {
    layer_id <- paste0(source_id, "-fill")
  }
  
  # Add the fill layer
  map <- mapgl::add_fill_layer(
    map = map,
    id = layer_id,
    source = source_id,
    source_layer = "default",  # H3T uses "default" source layer
    fill_color = fill_color,
    fill_opacity = fill_opacity,
    fill_outline_color = fill_outline_color,
    before_id = before_id
  )
  
  return(map)
}

#' Alternative implementation using custom JavaScript
#' 
#' This version injects custom JavaScript to handle H3T sources
#' Use this if the standard approach doesn't work with your mapgl version
#' 
#' @inheritParams add_h3t_source
#' 
#' @export
add_h3t_source_js <- function(map,
                              source_id,
                              url,
                              query_params = NULL,
                              minzoom = 0,
                              maxzoom = 22,
                              attribution = NULL) {
  
  # Build query string
  query_string <- ""
  if (!is.null(query_params) && length(query_params) > 0) {
    params <- vapply(names(query_params), function(name) {
      value <- query_params[[name]]
      if (!is.null(value) && value != "") {
        paste0(name, "=", utils::URLencode(as.character(value), reserved = TRUE))
      } else {
        NA_character_
      }
    }, character(1))
    params <- params[!is.na(params)]
    if (length(params) > 0) {
      query_string <- paste0("?", paste(params, collapse = "&"))
    }
  }
  
  full_url <- paste0(url, query_string)
  
  # Create JavaScript code to add source
  js_code <- sprintf(
    "
    map.addSource('%s', {
      type: 'vector',
      tiles: ['%s'],
      minzoom: %d,
      maxzoom: %d%s
    });
    ",
    source_id,
    full_url,
    minzoom,
    maxzoom,
    if (!is.null(attribution)) sprintf(",\n      attribution: '%s'", attribution) else ""
  )
  
  # Add to map's onRender hooks
  map$x$onRender <- c(map$x$onRender, js_code)
  
  return(map)
}


# Helper function to create color scales for H3T data
#' Create a color scale for H3T properties
#' 
#' @param property Property name to style
#' @param breaks Numeric vector of break points
#' @param colors Color vector (should be length(breaks) + 1 or length(breaks))
#' @param interpolate_type Interpolation type: "linear", "exponential", "categorical"
#' 
#' @return A MapLibre expression list
#' 
#' @examples
#' \dontrun{
#' color_scale <- h3t_color_scale(
#'   property = "species_count",
#'   breaks = c(1, 5, 10, 20, 50),
#'   colors = c("#fee5d9", "#fcae91", "#fb6a4a", "#de2d26", "#a50f15")
#' )
#' }
#' 
#' @export
h3t_color_scale <- function(property,
                           breaks,
                           colors,
                           interpolate_type = "linear") {
  
  if (length(colors) == length(breaks) + 1) {
    # Colors for ranges between breaks
    stops <- as.list(unlist(lapply(seq_along(breaks), function(i) {
      list(breaks[i], colors[i])
    })))
    stops <- c(stops, list(colors[length(colors)]))
  } else if (length(colors) == length(breaks)) {
    stops <- as.list(unlist(lapply(seq_along(breaks), function(i) {
      list(breaks[i], colors[i])
    })))
  } else {
    stop("colors must be length(breaks) or length(breaks) + 1")
  }
  
  switch(interpolate_type,
    "linear" = list(
      "interpolate",
      list("linear"),
      list("get", property),
      stops
    ),
    "exponential" = list(
      "interpolate",
      list("exponential", 1.5),
      list("get", property),
      stops
    ),
    "categorical" = list(
      "match",
      list("get", property),
      stops
    ),
    stop("Unknown interpolate_type")
  )
}

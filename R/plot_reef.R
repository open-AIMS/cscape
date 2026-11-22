## =============================================================================
## plot_reef.R
## Visualise the reef a project is built on -- site positions, their attributes,
## and (optionally) the larval connectivity between them.
##
## This plots the INPUTS, not a simulation result. It is the quickest way to
## check that a reef built with create_simulated_reef_data() /
## create_spatial_data() / create_connectivity_matrix() looks the way you
## intended, before spending an hour running it.
## =============================================================================

# -- internal: coerce whatever was passed into a data frame with long/lat -----
## Accepts an sf object, a plain data frame with coordinate columns, or a path
## to an .rds/.RData holding either.
#' @keywords internal
#' @noRd
as_site_table <- function(spatial, coords = c("long", "lat")) {
  if (is.character(spatial) && length(spatial) == 1L) {
    if (!file.exists(spatial)) {
      stop("Spatial file not found: ", spatial, call. = FALSE)
    }
    spatial <- readRDS(spatial)
  }
  
  ## sf objects carry coordinates in the geometry column, not as plain columns.
  if (inherits(spatial, "sf")) {
    if (!requireNamespace("sf", quietly = TRUE)) {
      stop("sf is required to read this spatial object.", call. = FALSE)
    }
    xy <- sf::st_coordinates(spatial)
    df <- as.data.frame(sf::st_drop_geometry(spatial))
    df[[coords[1]]] <- xy[, 1]
    df[[coords[2]]] <- xy[, 2]
  } else {
    df <- as.data.frame(spatial)
  }
  
  if (!"reef_siteid" %in% names(df)) {
    stop("The spatial data has no `reef_siteid` column.", call. = FALSE)
  }
  missing <- setdiff(coords, names(df))
  if (length(missing)) {
    stop("No coordinate columns found: ", paste(missing, collapse = ", "),
         ". Pass `coords = c(<x>, <y>)` if they are named differently.",
         call. = FALSE)
  }
  df$reef_siteid <- as.character(df$reef_siteid)
  df
}

# -- internal: connectivity array -> long data frame of source/dest pairs -----
## The array is [destination, source, ft]. Self-retention (the diagonal) is
## dropped, since it would draw a zero-length segment.
#' @keywords internal
#' @noRd
connectivity_edges <- function(conn, sites, ft = NULL, min_prob = 0) {
  if (is.character(conn) && length(conn) == 1L) {
    if (!file.exists(conn)) {
      stop("Connectivity file not found: ", conn, call. = FALSE)
    }
    conn <- readRDS(conn)
  }
  if (!is.array(conn) || length(dim(conn)) != 3L) {
    stop("`connectivity` must be a 3-D array [destination, source, ft].",
         call. = FALSE)
  }
  
  ## One coral type, or the mean across all of them.
  mat <- if (is.null(ft)) {
    apply(conn, c(1, 2), mean, na.rm = TRUE)
  } else {
    conn[, , ft]
  }
  
  dn <- dimnames(conn)
  dest_names <- if (!is.null(dn) && !is.null(dn[[1]])) dn[[1]] else sites
  src_names  <- if (!is.null(dn) && !is.null(dn[[2]])) dn[[2]] else sites
  
  idx <- which(mat > min_prob, arr.ind = TRUE)
  idx <- idx[idx[, 1] != idx[, 2], , drop = FALSE]   # drop self-retention
  if (nrow(idx) == 0L) {
    return(data.frame(source = character(0), dest = character(0),
                      prob = numeric(0), stringsAsFactors = FALSE))
  }
  
  data.frame(
    source = src_names[idx[, 2]],
    dest   = dest_names[idx[, 1]],
    prob   = mat[idx],
    stringsAsFactors = FALSE
  )
}

#' Plot the reef a project is built on
#'
#' Maps the sites in a spatial file, coloured by whichever attribute you pick,
#' and optionally draws the larval connectivity between them. This visualises
#' model INPUTS -- use it to check a reef before running it, not to look at
#' results.
#'
#' @param spatial An \code{sf} object, a data frame with coordinate columns, or
#'   a path to an \code{.rds} holding either. Typically
#'   \code{<fpath>/data/<Spatial_file>}, or the output of
#'   \code{\link{create_spatial_data}}.
#' @param connectivity Optional. A 3-D connectivity array
#'   \code{[destination, source, ft]} or a path to one. When supplied, dispersal
#'   is drawn as arrows from source to destination, with opacity scaled by
#'   probability.
#' @param colour_by Column used to colour the sites. Default \code{"k"}
#'   (carrying capacity). \code{"habitat"} and other character columns are
#'   treated as categorical; numeric columns get a continuous scale. Pass
#'   \code{NULL} for plain points.
#' @param size_by Column used for point size, or \code{NULL} for a fixed size.
#'   Default \code{"area"}.
#' @param label Logical. Label each site with its \code{reef_siteid}.
#' @param ft Integer or \code{NULL}. Which coral type's connectivity to draw.
#'   \code{NULL} (default) averages across types.
#' @param min_prob Numeric. Only draw dispersal edges above this probability.
#'   Connectivity values are typically tiny (1e-4 and below), so the default of
#'   \code{0} draws everything; raise it to thin a dense plot. This only filters
#'   what is already in the array -- if a reef has no off-diagonal connectivity
#'   there is nothing to draw, and the fix is to rebuild the array with a wider
#'   \code{neighbour_threshold} in \code{\link{create_connectivity_matrix}}.
#' @param coords Character vector of length 2 naming the coordinate columns for
#'   a plain data frame. Ignored for \code{sf} input.
#'
#' @return A \code{\link[ggplot2]{ggplot}} object.
#' @export
#'
#' @examples
#' \dontrun{
#' ## Straight from a project folder
#' plot_reef(file.path(fpath, "data", "reef_sites_simple_4sites.rds"))
#'
#' ## Colour by depth, size by carrying capacity
#' plot_reef(spatial, colour_by = "depth_med", size_by = "k")
#'
#' ## With connectivity overlaid
#' plot_reef(
#'   spatial      = file.path(fpath, "data", "reef_sites_simple_4sites.rds"),
#'   connectivity = file.path(fpath, "data", "connectivity_simple_4sites.rds")
#' )
#'
#' ## Brooder connectivity only (coral type 6), thinned
#' plot_reef(spatial, conn, ft = 6, min_prob = 1e-3)
#' }
plot_reef <- function(spatial,
                      connectivity = NULL,
                      colour_by    = "k",
                      size_by      = "area",
                      label        = TRUE,
                      ft           = NULL,
                      min_prob     = 0,
                      coords       = c("long", "lat")) {
  
  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    stop("ggplot2 is required for plot_reef(). ",
         "Install it with install.packages('ggplot2').", call. = FALSE)
  }
  
  df <- as_site_table(spatial, coords)
  df$.x <- df[[coords[1]]]
  df$.y <- df[[coords[2]]]
  
  for (arg in c("colour_by", "size_by")) {
    v <- get(arg)
    if (!is.null(v) && !v %in% names(df)) {
      warning("`", arg, " = \"", v, "\"` is not a column in the spatial data; ",
              "ignoring. Available: ", paste(names(df), collapse = ", "),
              call. = FALSE)
      assign(arg, NULL)
    }
  }
  
  p <- ggplot2::ggplot()
  
  ## --- connectivity underneath the points ---
  n_edges <- 0L
  if (!is.null(connectivity)) {
    edges <- connectivity_edges(connectivity, df$reef_siteid, ft, min_prob)
    ## Attach coordinates by site name, so a connectivity array whose dimnames
    ## are ordered differently to the spatial file still lines up.
    edges$x    <- df$.x[match(edges$source, df$reef_siteid)]
    edges$y    <- df$.y[match(edges$source, df$reef_siteid)]
    edges$xend <- df$.x[match(edges$dest,   df$reef_siteid)]
    edges$yend <- df$.y[match(edges$dest,   df$reef_siteid)]
    unmatched  <- sum(is.na(edges$x) | is.na(edges$xend))
    if (unmatched > 0L) {
      warning(unmatched, " connectivity edge(s) reference sites that are not ",
              "in the spatial file; dropped. Check that the array dimnames ",
              "match `reef_siteid`.", call. = FALSE)
      edges <- edges[!is.na(edges$x) & !is.na(edges$xend), , drop = FALSE]
    }
    n_edges <- nrow(edges)
    
    if (n_edges > 0L) {
      p <- p + ggplot2::geom_segment(
        data = edges,
        ggplot2::aes(x = .data$x, y = .data$y,
                     xend = .data$xend, yend = .data$yend,
                     alpha = .data$prob),
        colour = "#2166AC", linewidth = 0.4,
        arrow = ggplot2::arrow(length = ggplot2::unit(0.12, "cm"),
                               type = "closed")
      ) +
        ggplot2::scale_alpha_continuous(range = c(0.15, 0.9),
                                        name = "Dispersal\nprobability")
    }
  }
  
  ## --- sites on top ---
  pt_aes <- ggplot2::aes(x = .data$.x, y = .data$.y)
  if (!is.null(colour_by)) {
    pt_aes <- utils::modifyList(pt_aes,
                                ggplot2::aes(colour = .data[[colour_by]]))
  }
  if (!is.null(size_by)) {
    pt_aes <- utils::modifyList(pt_aes, ggplot2::aes(size = .data[[size_by]]))
  }
  
  ## size = NULL is not the same as "no size argument" -- ggplot warns about an
  ## empty aesthetic. Build the two calls separately.
  p <- p + if (is.null(size_by)) {
    ggplot2::geom_point(data = df, mapping = pt_aes, alpha = 0.9, size = 4)
  } else {
    ggplot2::geom_point(data = df, mapping = pt_aes, alpha = 0.9)
  }
  
  if (!is.null(colour_by) && is.numeric(df[[colour_by]])) {
    p <- p + ggplot2::scale_colour_viridis_c(option = "D", name = colour_by)
  } else if (!is.null(colour_by)) {
    p <- p + ggplot2::scale_colour_brewer(palette = "Set2", name = colour_by)
  }
  if (!is.null(size_by)) {
    p <- p + ggplot2::scale_size_continuous(range = c(3, 9), name = size_by)
  }
  
  if (isTRUE(label)) {
    p <- p + ggplot2::geom_text(
      data = df,
      ggplot2::aes(x = .data$.x, y = .data$.y, label = .data$reef_siteid),
      vjust = -1.1, size = 3, colour = "grey20"
    )
  }
  
  subtitle <- sprintf(
    "%d site%s%s", nrow(df), ifelse(nrow(df) == 1L, "", "s"),
    if (!is.null(connectivity)) {
      sprintf(" | %d dispersal path%s%s", n_edges,
              ifelse(n_edges == 1L, "", "s"),
              if (is.null(ft)) " (mean across coral types)"
              else sprintf(" (coral type %d)", ft))
    } else ""
  )
  
  p +
    ggplot2::coord_equal(clip = "off") +
    ggplot2::labs(title = "Reef sites", subtitle = subtitle,
                  x = "Longitude", y = "Latitude") +
    ggplot2::theme_minimal(base_size = 11)
}

#' Plot the reef used by a scenario
#'
#' Convenience wrapper around \code{\link{plot_reef}} that reads
#' \code{Spatial_file} and \code{Connectivity_file} for a scenario out of
#' \code{ScenarioID.xlsx}, so you don't have to name the files yourself.
#'
#' @param scenario_id The scenario whose input files should be plotted.
#' @param fpath Project folder containing \code{ScenarioID.xlsx} and
#'   \code{data/}.
#' @param connectivity Logical. Overlay the connectivity array.
#' @param ... Passed to \code{\link{plot_reef}} (\code{colour_by},
#'   \code{size_by}, \code{label}, \code{ft}, \code{min_prob}).
#'
#' @return A \code{\link[ggplot2]{ggplot}} object.
#' @export
#'
#' @examples
#' \dontrun{
#' plot_scenario_reef(1010001, fpath)
#' plot_scenario_reef(1010001, fpath, colour_by = "habitat",
#'                    connectivity = FALSE)
#' }
plot_scenario_reef <- function(scenario_id, fpath, connectivity = TRUE, ...) {
  if (!requireNamespace("readxl", quietly = TRUE)) {
    stop("readxl is required to read ScenarioID.xlsx.", call. = FALSE)
  }
  scen_file <- file.path(fpath, "ScenarioID.xlsx")
  if (!file.exists(scen_file)) {
    stop("ScenarioID.xlsx not found in ", fpath, call. = FALSE)
  }
  sc <- readxl::read_excel(scen_file, sheet = "ScenarioID",
                           na = c("NA", "N/A", "na"))
  row <- sc[sc$ID == scenario_id, ]
  if (nrow(row) == 0L) {
    stop("Scenario id ", scenario_id, " not found in ScenarioID.xlsx.",
         call. = FALSE)
  }
  
  spatial_path <- file.path(fpath, "data", row$Spatial_file[1])
  
  ## Connectivity_file may list several files with a trailing mode flag
  ## (/sequence or /random) -- take the first real filename.
  conn_path <- NULL
  if (isTRUE(connectivity) && !is.na(row$Connectivity_file[1])) {
    parts <- strsplit(as.character(row$Connectivity_file[1]), "/")[[1]]
    parts <- setdiff(parts, c("sequence", "random"))
    if (length(parts) > 1L) {
      message("Scenario ", scenario_id, " lists ", length(parts),
              " connectivity files; plotting the first (", parts[1], ").")
    }
    conn_path <- file.path(fpath, "data", parts[1])
  }
  
  plot_reef(spatial = spatial_path, connectivity = conn_path, ...)
}
# Pins down, in isolation, the two independent dplyr/sf/tidyr mistakes that
# caused initialise_ipm_predict()'s deduplication of the demography grid to
# silently do nothing (see NEWS.md and R/initialise_IPMpredict.R). Neither
# test calls initialise_ipm_predict() itself (that also requires fitted brms
# models), but each documents and locks in one mechanism as a standalone,
# dependency-light fact.

test_that("select() on an sf object keeps geometry attached, defeating distinct() on the requested columns alone", {
  # This is the actual, primary defect: reef_spatial is an sf object, and
  # dplyr::select() on it dispatches to sf's own select.sf(), which keeps the
  # geometry column "sticky" regardless of what was requested. Reproduced
  # here with 3 synthetic sites sharing identical (ub_med, depth_med) but
  # genuinely different locations -- exactly the real-world case where two
  # reef sites happen to have the same measured wave exposure/depth.
  sites <- sf::st_as_sf(
    data.frame(ub_med = c(0.3, 0.3, 0.3), depth_med = c(5, 5, 5),
               lon = c(1, 2, 3), lat = c(1, 2, 3)),
    coords = c("lon", "lat")
  )

  reef_covars_buggy <- sites |> dplyr::select(ubed90_median = ub_med, depth_cont = depth_med)
  expect_s3_class(reef_covars_buggy, "sf")  # geometry is still attached
  expect_equal(nrow(dplyr::distinct(reef_covars_buggy)), 3)  # distinct() sees 3 "different" rows

  reef_covars_fixed <- sites |> sf::st_drop_geometry() |>
    dplyr::select(ubed90_median = ub_med, depth_cont = depth_med)
  expect_false(inherits(reef_covars_fixed, "sf"))
  expect_equal(nrow(dplyr::distinct(reef_covars_fixed)), 1)  # correctly collapses to 1 unique pair
})

test_that("distinct() is a no-op when called after a per-row-unique ID column is added", {
  # A second, independent defect: even once geometry is out of the way,
  # adding a uniquely-valued ID column before distinct() would still defeat
  # it. Built with rbind() rather than tidyr::crossing() here, deliberately --
  # crossing() does its own internal deduplication of plain data.frame inputs
  # (see the test above's sibling investigation in this PR's history), which
  # would mask the specific effect this test targets. rbind() has no such
  # behaviour, so the duplicate rows below are guaranteed to survive until
  # distinct() is (or isn't) able to remove them.
  row <- data.frame(ln_colonyarea_t = 0, ubed90_median = 0.3, depth_cont = 5)
  grid <- rbind(row, row, row)
  expect_equal(nrow(grid), 3)  # 3 genuinely duplicate rows

  buggy <- grid |>
    dplyr::mutate(ID = paste0("a_", dplyr::row_number())) |>
    dplyr::distinct()
  expect_equal(nrow(buggy), 3)  # distinct() removes nothing: ID makes every row unique

  fixed <- grid |>
    dplyr::distinct() |>
    dplyr::mutate(ID = paste0("a_", dplyr::row_number()))
  expect_equal(nrow(fixed), 1)  # correctly collapses to the single unique row
})

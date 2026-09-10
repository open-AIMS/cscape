# cscape (development version)

## Bug fix: IPM demography grid was not actually deduplicated, corrupting growth/survival/growth-variance for larger size classes

### The problem

`initialise_ipm_predict()` builds a grid (`ipm_predict`) that crosses every
mesh point with every site's `(ubed90_median, depth_cont)` covariate pair,
predicts growth/survival/growth-variance (`sigma`) on it via the fitted
`brms` models, and is meant to immediately collapse that grid down to one row
per **unique** covariate pair — sites that happen to share identical
covariates don't need their own separate prediction, since the model has no
site-identity term and would predict identical values for them anyway. The
code's own comment says as much: *"For simple cases when wave exposure is
set to be a single value, the above code will result in replicated rows.
therefore, remove duplicates."*

That deduplication was silently failing, for two independent reasons:

1. **`reef_spatial` is an `sf` object.** `reef_covars <- reef_spatial |>
   select(ubed90_median = ub_med, depth_cont = depth_med)` dispatches to
   sf's own `select.sf()`, which keeps the geometry column attached
   *regardless of what was requested* (a well-known sf/dplyr interaction).
   Since every site has its own distinct physical location, two sites
   sharing identical `ub_med`/`depth_med` still differed in this hidden
   geometry column — so `distinct()` correctly (by its own logic) found zero
   true duplicates and removed nothing, for **every** project, not only ones
   with colliding covariates. Confirmed directly: `attr(reef_covars,
   "sf_column")` and `sf::st_geometry(reef_covars)` both remained valid
   after the `select()` call.
2. **Even with geometry out of the way, the `distinct()` call ran on data
   that already had a per-row-unique `ID` column** (`mutate(ID =
   paste0("a_", row_number()), ...)` ran *before* `distinct()`), which alone
   would have made every row "different" and defeated deduplication even on
   a plain `data.frame`.

The practical effect: `ipm_predict` ended up with `n_meshpoints × n_sites`
rows instead of one row per unique covariate pair, for essentially every
real project (any project with more than one site). Downstream,
`create_ipm()` selects a site's row for the current mesh point with a
hardcoded positional slice (assuming exactly one row per mesh point exists
for a given covariate pair) — with the true row count inflated by a factor
of (however many sites shared, or merely coexisted alongside, that
covariate pair), this slice silently picked up the **wrong mesh points'**
growth, survival, and (worst of all) growth-variance (`sigma`) values for
every size class beyond roughly the first `100 / n_sites` of them.

Two related, separate defects compounded this for `sigma` specifically: it
was stored as a whole-project vector (`ipm_input[[ft]]$sigma_growth`)
completely disconnected from `ipm_predict`, and read back via a hardcoded
`N_SIZE_CLASSES` positional slice that never filtered by
`ubed90_median`/`depth_cont` at all — unlike `growth`/`surv`, which were (and
remain) correctly filtered to the current site's own covariate pair first.
This meant `sigma_growth` was wrong for **any** project with more than one
site, whether or not covariates collided, silently degrading growth-variance
for the majority of size classes in almost every real run to date.

### Concrete impact

In a 3-site test project built with identical site covariates (a case that
does hit the collision path), IPM column 100 (a 200 cm-diameter coral) was
computed using growth/survival/sigma fitted for mesh point 34 — a 5.85
cm-diameter coral — because only mesh points 1 through `ceil(100 / 3) = 34`
were ever reachable. This is not a subtle numerical difference: the largest
two-thirds of a coral's size range never received its own fitted demography.
The population-level consequence, observed directly: two functional types'
cover trajectories diverged completely from a correctly-indexed
reconstruction over the course of a multi-year simulation.

### The fix

- `R/initialise_IPMpredict.R`: `reef_covars` is now built via
  `reef_spatial |> sf::st_drop_geometry() |> select(...)`, and `distinct()`
  now runs *before* the `ID` column is added, so both routes to a no-op are
  closed. `sigma_growth` is now stored as an `ipm_predict` column (alongside
  `growth`/`surv`), rather than a separate whole-project vector.
- `R/create_ipm.R`: `sigma_growth` is now read from the same
  covariate-filtered `ipm_predict_subset` as `growth`/`surv`, using the
  functional type's own mesh point count (`n_sizes`) rather than the global
  `N_SIZE_CLASSES` constant. The subset is additionally defended with an
  explicit dedup (`!duplicated()`), explicit mesh-point ordering
  (`order()`), and a loud `stop()` if it doesn't resolve to exactly one row
  per mesh point — so a future regression here fails immediately and
  legibly instead of silently corrupting results.

### Compatibility note

**This changes simulation output** for any project where two or more sites
share an identical `(ub_med, depth_med)` pair, and (independently, via the
`sigma_growth` fix) for **any** project with more than one site. Results
from existing runs of such projects are not reproducible against this
version and should be considered affected by the bug described above, not a
baseline to match. See the linked issue/PR for the full investigation,
including the small reproducible test cases added in `tests/testthat/`
(`test-create_ipm.R`, `test-initialise_ipm_predict.R`) that exercise both
failure modes directly.

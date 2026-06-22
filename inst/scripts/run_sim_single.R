# run_sim_single.R — sequential scenarios, mean demography.
# Thin wrapper over cscape::run_cscape_batch(). Expects scenario_list, fpath,
# EXPORT_ADRIA, USE_CACHED_IPM in scope (set by run_sim_local.R).
run_cscape_batch(
  scenarios      = scenario_list,
  fpath          = fpath,
  draws          = NA,
  parallel       = FALSE,
  export_adria   = EXPORT_ADRIA,
  use_cached_ipm = USE_CACHED_IPM
)

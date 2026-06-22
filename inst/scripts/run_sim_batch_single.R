# run_sim_batch_single.R — scenarios in parallel, mean demography.
# Thin wrapper over cscape::run_cscape_batch().
run_cscape_batch(
  scenarios      = scenario_list,
  fpath          = fpath,
  draws          = NA,
  parallel       = TRUE,
  n_cores        = N_CORES,
  export_adria   = EXPORT_ADRIA,
  use_cached_ipm = USE_CACHED_IPM
)

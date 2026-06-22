# run_sim_batch_parallel.R — full scenario x draw grid in parallel.
# Thin wrapper over cscape::run_cscape_batch().
run_cscape_batch(
  scenarios      = scenario_list,
  fpath          = fpath,
  draws          = sim_seq,
  parallel       = TRUE,
  n_cores        = N_CORES,
  cyc_seq        = cyc_seq,
  export_adria   = EXPORT_ADRIA,
  use_cached_ipm = USE_CACHED_IPM
)

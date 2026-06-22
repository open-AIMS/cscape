
# RUN_TYPE maps onto two arguments of run_cscape_batch():
#   single          -> draws = NA,      parallel = FALSE
#   parallel        -> draws = sim_seq, parallel = TRUE
#   batch_single    -> draws = NA,      parallel = TRUE
#   batch_parallel  -> draws = sim_seq, parallel = TRUE

valid_types <- c("single", "parallel", "batch_single", "batch_parallel")
if (!RUN_TYPE %in% valid_types) {
  stop("Invalid RUN_TYPE. Choose one of: ", paste(valid_types, collapse = ", "))
}

run_cscape_batch(
  scenarios      = scenario_list,
  fpath          = fpath,
  draws          = if (RUN_TYPE %in% c("parallel", "batch_parallel")) sim_seq else NA,
  parallel       = RUN_TYPE %in% c("parallel", "batch_single", "batch_parallel"),
  n_cores        = N_CORES,
  cyc_seq        = cyc_seq,
  export_adria   = EXPORT_ADRIA,
  use_cached_ipm = USE_CACHED_IPM
)

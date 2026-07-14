## =============================================================================
## layout.R
##
## Single source of truth for the population-vector layout.
##
## Four coordinate frames are in play. They describe the SAME 100 size classes
## from different offsets, and every positional index in the codebase is one of
## them. 
##
##   out_array value dim (107)   nt (105)      nt_pred / ipm kernel (103)
##   ------------------------------------------------------------------------
##     1  cover                   -             -
##     2  external eggs      ->   1             -
##     3  settlers received  ->   2             -
##     4  internal eggs      ->   3        ->   1
##     5  internal larvae    ->   4        ->   2
##     6  total settlers     ->   5        ->   3
##     7:106  size classes   ->   6:105    ->   4:103
##   107  lambda                  -             -
##
## Derivation, for anyone checking:
##   nt      <- out_array[, , , , , VAL_NT]      # 105 slots
##   nt_pred <- t(nt[, NT_TO_NTPRED])            # 103 rows
##   values[, 4:106] <- t(nt_pred)               # back into out_array
## so nt_pred[NTP_SIZE, ], nt[6:105] and out_array[..., VAL_SIZE] are the same
## 100 size classes.
##
## This file is sourced both by the cscape package and by the standalone
## scripts, so it must contain plain top-level assignments only 
## =============================================================================

## --- the fundamental quantity ------------------------------------------------
## Set by the IPM mesh in the demography files. Everything else is derived.
N_SIZE_CLASSES <- 100L

## Discrete early life stages carried in `nt`:
##   1 external eggs, 2 settlers received, 3 internal eggs,
##   4 internal larvae, 5 total settlers (post juvenile cap)
N_EARLY_STAGES <- 5L

## --- frame lengths -----------------------------------------------------------
NT_LEN      <- N_EARLY_STAGES + N_SIZE_CLASSES   # 105
NT_PRED_LEN <- NT_LEN - 2L                       # 103 (drops the first 2 stages)
VALUE_LEN   <- NT_LEN + 2L                       # 107 (adds cover and lambda)

## --- out_array value dimension -----------------------------------------------
VAL_COVER      <- 1L
VAL_NT         <- 2L:(NT_LEN + 1L)               # 2:106  -- the whole nt vector
VAL_SIZE_START <- 2L + N_EARLY_STAGES            # 7
VAL_SIZE_END   <- VALUE_LEN - 1L                 # 106
VAL_SIZE       <- VAL_SIZE_START:VAL_SIZE_END    # 7:106  -- the size classes
VAL_LAMBDA     <- VALUE_LEN                      # 107
VAL_NT_PRED    <- 4L:(VALUE_LEN - 1L)            # 4:106  -- where nt_pred lands

## --- nt frame (105) ----------------------------------------------------------
NT_EARLY       <- 1L:N_EARLY_STAGES              # 1:5
NT_TO_NTPRED   <- 3L:NT_LEN                      # 3:105  -- slice that becomes nt_pred

## --- nt_pred / IPM kernel frame (103) ----------------------------------------
NTP_DISCRETE   <- 1L:3L                          # 1:3    -- eggs, larvae, settlers
NTP_SETTLERS   <- 3L                             # settlers row
NTP_SIZE_START <- 4L
NTP_SIZE_END   <- NT_PRED_LEN                    # 103
NTP_SIZE       <- NTP_SIZE_START:NTP_SIZE_END    # 4:103  -- the size classes

## --- disturbance array (a different axis entirely) ---------------------------
## disturbances[year, site, replicate, variable]:
##   1 DHW, 2 DHW_site, 3 cyclone, 4:7 COTS bins
DIST_DHW       <- 1L
DIST_DHW_SITE  <- 2L
DIST_CYCLONE   <- 3L
DIST_COTS      <- 4L:7L

## --- self-check --------------------------------------------------------------
## fires at source() time rather than producing a silently wrong array.
stopifnot(
  "layout.R: VAL_NT must span the whole nt vector"        = length(VAL_NT) == NT_LEN,
  "layout.R: VAL_SIZE must cover every size class"        = length(VAL_SIZE) == N_SIZE_CLASSES,
  "layout.R: NTP_SIZE must cover every size class"        = length(NTP_SIZE) == N_SIZE_CLASSES,
  "layout.R: NT_TO_NTPRED must match the nt_pred length"  = length(NT_TO_NTPRED) == NT_PRED_LEN,
  "layout.R: VAL_NT_PRED must match the nt_pred length"   = length(VAL_NT_PRED) == NT_PRED_LEN
)

# Model evaluation and outputs

*How the model was evaluated, and what it produces.*

## Model evaluation

Several model evalutions have been conducted (REF) through comparison with the
AIMS Long-Term Monitoring Program (LTMP (Miller et al. 2018, Emslie et al. 2020)). This
allowed evaluation of model trajectories in the hindcast years (2008-2024) against
empirical observations from this period. Two time-series datasets were available from
the AIMS LTMP: coral cover from fixed-position photo transect data at three sites on the
leeward north-east slope of the reefs, and total coral cover estimates from manta tow
surveys. The fixed-position phototransects at each site comprise 5 x 50m transects
along which photographs are taken and later analysed with a point-intercept method
(Miller et al. 2018). Manta tow is a monitoring technique where an observer (on snorkel)
is towed behind a boat and makes visual assessments, recording the average total coral
cover in \~10 m wide bands on consecutive tows which are \~200 m in length (Miller et
al. 2018). The surveys follow the reef perimeter, usually on the reef slope, and while they
are less accurate than the fixed-position photo transects, they provide broader spatial
information across the reef (Miller et al. 2018).

To assess the C\~scape model performance at the GBR case studies, we compared
simulated coral cover against the two empirical datasets. The C\~scape model outputs
were spatially filtered to select only the reef slope and sheltered slope sites of the 14
target reefs within the four clusters. Time-series of total cover was plotted for each of
these modelled sites and visually examined against the three LTMP fixed-position sites
in each reef, and against the mean manta tow estimates of total coral cover.

Empirical observations were then temporally aligned to the model's annual time steps
(1 January-31 December) by assigning surveys conducted after July to the subsequent
model year. For each reef, we calculated Pearson’s correlation and Spearman’s rank
correlation to assess trend alignment, Root Mean Square Error to estimate absolute
accuracy, and Percent Bias to identify systematic over- or under-estimation of the
simulated coral cover relative to the observed empirical coral cover. We also calculated
spatial coverage: the percentage of empirical coral cover observations that fell within
the 5th–95th percentile range of simulated coral cover values across all modelled reef
slope sites in that year, where a higher value indicates that the empirical observations
fall within the range of spatial variability simulated by the model. Metrics were
calculated at the reef level, pooled within each cluster, and pooled globally across all
reefs.

![Evaluation of C\~scape hindcast trajectories of total coral cover (%) a](images/fig-048-021.png)

***Figure 20.*** *Evaluation of C\~scape hindcast trajectories of total coral cover (%) against empirical monitoring data. Trajectories from C\~scape are shown for individual sites (blue lines) for two reefs within the four case study clusters that had data from the Australian Institute of Marine Science Long-Term Monitoring Program (AIMS LTMP) available for comparison, subset for those sites in the 'slope' or 'sheltered slope' geomorphic zones. The thick darker blue line shows the mean across these sites. Lizard Island Cluster and Davies Reef Cluster had additional LTMP reefs shown in Fig. S20 of the paper. The right-hand panel shows an example map of one of the reefs in the year 2024 with the colour gradient showing total coral cover. Data from the AIMS LTMP are shown from fixed-position phototransects (black lines) and manta tow surveys (grey lines). LTMP fixed-position photo transect data are from three sites on the leeward north-east slope of the reefs. In contrast, LTMP manta tow surveys provide estimates from around the reef perimeters, targeting the reef slope. While manta tow surveys are less accurate than fixed-position phototransects, they offer broader spatial information across the reef. The Root Mean Square Error (RMSE) and Spearman’s correlation is shown for the comparison of model trajectories to manta tow and phototransects in the top left of each panel, see Appendix 3.3 for further quantitative evaluation.*

## Hierarchical outputs

for three Shared Socioeconomic Pathways (SSPs), averaged across all sites, case studies, Global Climate
Models (GCMs) and GCM realisations. (b) Coral cover for SSP2-4.5 across the four case studies. (c) Moore
Reef Cluster (North GBR) under SSP2-4.5 showing 200 future climate trajectories (light grey lines; 10 GCMs ×
20 realisations). Dark grey lines show the mean trajectory for each GCM, gold shows the grand mean, and the
black line highlights a single realisation from MRI-ESM2-0 selected for further examination. (d) The MRI-
ESM2-0 realisation decomposed across spatial scales: black shows the overall case study mean (334 sites),
light blue shows each site, dark blue shows reef-level means, and orange highlights a representative (median)
site. (e) Trajectories for that representative site based on 200 replicate simulations (light orange lines), each
sampling a posterior draw (out of 8000) from the Bayesian regressions describing coral vital rates. Dark
orange line is the projection run using the median of the Bayesian posterior draws. Greyscale tiles show the
magnitude of the mean annual maximum degree heating week (DHW) in the climate scenario of d) and e).

![Hierarchical decomposition of coral-cover projections and associated v](images/fig-049-023.png)

***Figure 21.*** *Hierarchical decomposition of coral-cover projections and associated variability across spatial and climate scales. The top panel illustrates the sources of variability and uncertainty assessed in this study, with numbers indicating the levels considered and letters linking to panels (a)–(e), which present simulated total coral-cover trajectories from 2008 to 2100 as projected by the C\~scape modelling framework. (a) Coral cover*

---

[← Manual contents](README.md)

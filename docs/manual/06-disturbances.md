# Disturbances

*Thermal stress, cyclones and crown-of-thorns starfish.*

## Acute disturbances

Temperature stress, cyclones, and Acanthaster Crown-of-Thorns starfish (COTS) outbreaks
are implemented as acute disturbances that may occur in any given year and kill a proportion
of the corals. Three disturbance-mortality functions (Cresswell et al. 2024) are used, where
mortality (as proportional change in the coral cover) is simulated to occur in annual timesteps
as a function of the disturbance magnitude at each site in each year.

![Bleaching mortality probability as a function of the maximum Degree He](images/fig-020-008.png)

***Figure 9.*** *Bleaching mortality probability as a function of the maximum Degree Heating Weeks at a site shown for the six coral types at five depths. Coral types are parameterised with a relative bleaching susceptibility (see Table S 1) based on the approach used in (Ortiz et al. 2014) with information from (Hughes et al. 2018) and Crossman et al (In review). For example, a ‘counterfactual’ study, simulating past and future coral cover trajectories on the GBR collected environmental forcings as follows: Historical (2008–2024) and future (2024–2100) environmental forcings (thermal stress, cyclones, and COTS) follow (Bozec et al. 2022, 2025, Cresswell et al. 2024). Briefly, historical annual maximum DHW values were obtained from climatology data from NOAA, historical exposure to cyclones was derived from information from the Australian Bureau of Meteorology in combination with modelling of wave heights (Puotinen et al. 2016), while the density of adult COTS arriving to each reef was simulated for hindcast and future projections using the ReefMod-GBR model (Bozec et al. 2025) (Appendix 4.2).*

## Thermal stress

Heat stress mortality is modelled as a function of site depth, coral type and the maximum
DHW assigned to that site:
$$m_{\text{init},\,ft,\,site} = w_{site} \cdot s_{ft} \cdot \frac{e^{\,0.17 + 0.35 \cdot DHW_{site}} - 1}{100}$$

with wsite being the depth coefficient and sft being the bleaching sensitivity of a coral type
(Table S 1)
The depth coefficient was calculated as:
$$w_{site} = e^{-0.07551\,(site_{depth} - 2)}$$
Annual mortality (M) was then calculated as described in the main text to give (Figure 9)

$$M_{ft,\,site} = \begin{cases}
0 & \text{if } DHW_{site} < 3 \\[4pt]
1 - \left(1 - m_{\text{init},\,ft,\,site}\right)^{6} & \text{if } DHW_{site} > 0
\end{cases}$$

For each case study, 30 scenarios across 20 stochastic realisations were run. The 30
scenarios were characterised by projections of Sea Surface Temperatures (SST) from
the sixth phase of the Coupled Model Intercomparison Project (CMIP6) under three
shared socioeconomic pathways (SSPs) SSP1, SSP2, SSP3, and associated emissions
trajectories SSP1-2.6, SSP2-4.5, SSP3-7.0. Previous work (McWhorter et al. 2022, Bozec
et al. 2025) has downscaled SST projections from 10 CMIP6 global climate models
(GCMs): CNRM-ESM2-1, EC-Earth3-Veg, IPSL-CM6A-LR, MRI-ESM2-0, UKESM1-0-LL,
GFDL-ESM4, MIROC-ES2L, MPI-ESM1-2-HR, MIROC6, NorESM2-LM. In hindcasts, DHW
and cyclone inputs were fixed to the observed annual values across scenarios and
realisations, while COTS could vary due to the stochasticity in ReefMod-GBR. We used
20 synthetic tracks of cyclones for forecasts, which were fixed across the 30 scenarios
(Wolff et al. 2016, Bozec et al. 2025). DHW varied according to the SSP and GCM across
scenarios, while across realisations the exact timing of DHW were shuffled within
decades to create stochasticity and reflect uncertainty in the exact timing of thermal
stress (Bozec et al. 2025). The resulting 600 simulations per cluster (10 GCMs x 3 SSPs x
20 realisations) utilised median growth and survival rates derived from the Bayesian
regressions.

These SST projections were available at coarse spatial resolution (80-500km), but
downscaled to 10 km resolution using semi-dynamical shelf-sea modelling (McWhorter
et al. 2022). Annual maximum Degree Heating Weeks (DHW) were computed from the
SST projections.

A major uncertainty in climate projections is how sensitive global warming is to
greenhouse gas emissions. Equilibrium Climate Sensitivity (ECS), which measures the

![Average Degree Heating Weeks (DHW) projections for each Great Barrier ](images/fig-023-009.png)

***Figure 10.*** *Average Degree Heating Weeks (DHW) projections for each Great Barrier Reef case study (panels) and each Shared Socioeconomic Pathway (coloured lines and ribbons). Solid lines indicate the ensemble mean for each Shared Socioeconomic Pathway (SSP), representing the average across all contributing climate models and site-specific realisations. Shaded ribbons represent the 95% confidence interval, illustrating the degree of uncertainty and spread between different climate model projections.*

temperature rise from a sustained doubling of CO₂, helps compare climate models. This
selection of climate models span a range of climate sensitivities (Bozec et al. 2025).

![Degree Heating Weeks (DHW) projections for each Great Barrier Reef (GB](images/fig-024-010.png)

***Figure 11.*** *Degree Heating Weeks (DHW) projections for each Great Barrier Reef (GBR) case study (panels) and each Shared Socioeconomic Pathway (coloured lines and ribbons). Panels are organised with Shared Socioeconomic Pathways (SSPs) as columns and the 4 GBR case studies as rows. Within each panel, light grey lines represent individual realisations (n=20) of each Global Climate Models (n=10). Dark grey lines denote the mean trajectories of each climate model (n= 10), with letter indicating the starting letter of the specific climate model. The bold, coloured lines represent the multi-model ensemble mean for each scenario.*

We further downscaled future thermal stress from the reef level to the individual site level
(\~250 m), using high-resolution hindcasts from the eReefs RECOM model (Steven et al.
2019). This was done for the period from 1 November in the preceding year through to 30
April in the years 2016, 2017 and 2020 (i.e., years with the historically higher acute thermal
stress) for each of the four GBR case studies. Sea surface DHW was modelled, as depth was
handled separately in the coral mortality functions (Figure 9).

We overlaid the C\~scape reef sites onto the RECOM grid (\~250x250m) and assigned each
site with the closest RECOM grid value.
For each site, i within a reef, we calculated the residual deviation, Ri,y, for each year, y, from
the reef-wide mean DHW ($DHW_{reef,y}$).
$$R_{i,y} = DHW_{i,y} - DHW_{reef,y}$$
Preliminary data analysis suggested that the spatial variability scaled with increasing heat
stress; we therefore fitted a global logarithmic relationship between the site residuals and
reef-level DHW across all clusters:
$$|R| = a_0 + a_1 \log\left(DHW_{reef}\right)$$
Where $a_0$ and $a_1$ are the estimated parameters ($a_0 = 0.301$, $a_1 = 0.109$).

To preserve site-specific spatial characteristics, we derived a modifier ($b_i$) representing the
relative deviation of a site's observed residual from the globally predicted mean residual:
$$b_{i,y} = \frac{R_{i,y}}{a_0 + a_1 \log\left(DHW_{reef,y}\right)}$$

![Spatial downscaling of reef-level thermal stress](images/fig-026-011.png)

***Figure 12.*** *Spatial downscaling of reef-level thermal stress. The reef-level average annual maximum Degree Heating Weeks (DHW) value is translated into site-specific values (colour gradient) based on analysis on RECOM modelling during historical bleaching events. The spread of DHW across sites that would result for (a) the Moore Reef and (b) the Heron Island Cluster is shown for a 4 DHW event (left) and an 8 DHW event (right).*

![Degree Heating Weeks (DHW) projections averaged to the site level acro](images/fig-026-012.png)

***Figure 13.*** *Degree Heating Weeks (DHW) projections averaged to the site level across Global Climate Models and realisations for each cluster and each Shared Socioeconomic Pathway.*

For each site, we calculated the mean modifier, bi, across the three RECOM years. Site-level
DHW was then calculated annually as:

$$DHW_{i,t} = DHW_{reef,t} + b_i \left(a_0 + a_1 \log\left(DHW_{reef,t}\right)\right)$$

![Figure 14](images/fig-027-013.png)

***Figure 14.***

## Cyclones

The cyclone exposure at each reef in each year was determined with the approach used
in (Bozec et al. 2022, Cresswell et al. 2024) and all sites within a reef received the same
cyclone category value. Past exposure to cyclones for all GBR reefs was derived from
sea-state predictions of wave height (Puotinen et al. 2016). The potential for a coral-
damaging sea state (wave height >4 m) was determined using a map of wind speed
every hour within 4 km pixels across the GBR for cyclones between 2008 and 2024. Any
reef containing a combination of wind speed and duration capable of generating >4 m
waves, assuming sufficient fetch, was scored as positive for potential coral-damaging
sea state in the respective year. In these cases where damaging waves were predicted,
an estimate of cyclone category was deduced from the distance to the cyclone track
extracted from the BoM historical database (http://www.bom.gov.au/cyclone/tropical-
cyclone-knowledge-centre/understanding/tc-info/)

![Cyclone events by reef across Great Barrier Reef (GBR) case studies](images/fig-028-014.png)

***Figure 15.*** *Cyclone events by reef across Great Barrier Reef (GBR) case studies. Annual projections of cyclone intensity (Categories 0–5) across the simulated time period. Panels represent the four GBR case studies (rows), arranged latitudinally. Within each panel, individual points represent discrete cyclone realisations (n = 20), jittered to illustrate the frequency and magnitude of events. Points are coloured according to individual reefs within each case study. The black line represents a cluster-wide mean intensity per year. Within this modelling framework, cyclone trajectories are treated as a stochastic disturbance regime that remains stationary across all Shared Socioeconomic Pathways (SSPs) and Global Climate Models (GCMs).*

Table S 9. Cyclone categories and their associated wind speeds, as defined by the Bureau of Meteorology, were
used to convert cyclone category to wind speed for the cyclone-mortality function (Figure 16).

Cyclone category        Windspeed
1                       24.5 m/s
2                       32.5 m/s
3                       44.2 m/s
4                       55.3 m/s
5                       65 m/s

![Windspeed and the predicted proportion of mortality which is applied t](images/fig-029-015.png)

***Figure 16.*** *Windspeed and the predicted proportion of mortality which is applied to the coral cover of each coral type. Dashed vertical lines indicate cyclone categories 1-5 from left to right (see Table S 9).*

## Crown-of-Thorns starfish

To account for the fact that coral consumption scales significantly with starfish
diameter, we disaggregated total adult densities ((ind. ha-1, which were obtained from
output from ReefMod-GBR) into four size-cohorts (10, 15, 25, and 45 cm). This
disaggregation was based on empirical data provided by GBRMPA COTS Control
Program cull data cluster proportions, which allowed the model to reflect regional
differences in starfish demography (Miller et al. 2018). These proportions were filtered
to reflect a representative background population structure. Any reefs surveyed by the
COTS Control Program that matched those within the GBR case studies were examined
to calculate a mean proportional frequency for each size class and each case study
(Table 1).Site-level abundance in any given timestep was determined by multiplying the
total ReefMod adult density by these cluster-specific proportions. The resulting cohort
densities were then scaled to the physical area of individual reef sites.
Table S 10. Proportions derived from filtered GBRMPA COTS Control Program cull data

GBR case            Cohort 1 (10            Cohort 2 (15     Cohort 3 (25     Cohort 4
study             cm)                     cm)              cm)              (45 cm)

Davies Reef       0.06                    0.28             0.42             0.24

Lizard Island     0.08                    0.36             0.4              0.15

Moore Reef        0.45                    0.32             0.16             0.07

Heron Reef        0.01                    0.04             0.24             0.67

We estimated annual coral consumption by fitting a linear model to empirical feeding
data in (Keesing and Lucas 1992), which related starfish size to the daily area of coral
killed (cm2 day-1). The yearly consumption for each cohort was calculated as:

$$M_{COTS} = 365 \times \left(10.76 \cdot size - 192.69\right)$$

The total annual potential coral consumption at a site was calculated by summing the
consumption of all four COTS size-cohorts based on their specific abundances:

$$M_{total\,COTS} = \sum_{cohorts\,=\,1}^{4} COTS_{cohort} \times \left(10.76 \times cohorts - 192.69\right) \times 365$$

Where $COTS_{cohort}$ is the abundance of COTS in size-cohort cohorts. The feeding rate for
the smallest cohort (10 cm) was manually set to zero reflects biological observations
that starfish of this size have not yet transitioned from a diet of crustose coralline algae
to a significant coral diet (Engelhardt et al. 1999).
Total predation was allocated across coral functional types using a susceptibility-
weighted selection ratio, which considers both the inherent preference for a coral type
and its current availability. Following De’ath and Moran (1998), susceptibility values
(Odds) were assigned to each functional type (Table S 1). For each site, a selection ratio
(SR) is calculated by multiplying the inherent preference (Odds) by the proportional
cover of that coral type. This ensures that COTS predation shifts dynamically as
different coral groups become more or less abundant.

$$SR_{ft} = \frac{Odds_{ft} \times Cover_{ft}}{\sum Odds \times Cover}$$

The resulting proportion of total coral area removed was applied as a uniform
proportional mortality across the coral size structure. To prevent local extinction within
a single time step, total annual mortality was capped at 95%.

## Example COTS in a counterfactual

The projected density of adult COTS individuals per hectare (10,000 m2) was obtained
for each reef and year from output from the ReefMod-GBR (v7.2) simulations (Figure 17).

![Adult Crown-of-Thorns-Starfish (COTS) density by Shared Socioeconomic ](images/fig-032-016.png)

***Figure 17.*** *Adult Crown-of-Thorns-Starfish (COTS) density by Shared Socioeconomic Pathway (SSP) and Great Barrier Reef (GBR) case study. Projections of adult COTS density arriving to reefs per hectare as simulated by ReefMod-GBR. Within each panel, light grey lines represent individual realisations (n = 20 replicates x 10 Global Climate Models) across all reefs within the cluster. The bold, coloured lines represent the multi-model ensemble mean for each scenario.*

---

[← Manual contents](README.md)

# Connectivity

*Larval dispersal between sites, and how populations become metapopulations.*

## Connectivity

Each site is modelled independently, but sites are linked into a broader metacommunity
via the dispersal of larvae. This larval transport is governed by connectivity matrices.

## Metacommunities via connectivity modelling

We used biophysical modelling to simulate the dispersal, survival and settlement of
larvae from the five broadcast spawning coral types to connect populations across the
mosaic of sites in each of the four case studies. This workflow had four main steps: 1)
hydrodynamic modelling, 2) particle tracking, 3) post-processing to impose coral larvae
biology and behaviour onto the particles, and 4) generation of transition probability
matrices describing the probability of a larvae being produced at each site in the reef
cluster travelling to every other site in the cluster, surviving its dispersal and
successfully settling. Full details on this process are given in Appendix 2.2.3 and see
(Ani et al. 2024).

For the Brooding Pocilloporidae coral type, we did not use this workflow, instead, we
made several assumptions regarding the survival and settlement of brooding corals. We
assumed that 3% of brooding corals would survive and successfully settle. Of these
successful settlers, we assumed 90% would stay within the site of release, and the
remaining 10% were partitioned to any sites within a 1 km radius of the release site
(Doropoulos et al. 2015, Sartori et al. 2025).

Following approaches in previous work (Cresswell et al. 2024, Bozec et al. 2025), we
linked the fine-scale C\~scape modelling to larger GBR-wide modelling (ReefMod-GBR
(Bozec et al. 2022, 2025). While some reefs may be considered as isolated systems, we
assumed that the reef clusters modelled in the present study receive coral larvae
supplied from reefs outside the modelled domain given the high connectivity across
reefs of the Great Barrier Reef (Hock et al. 2017, Condie et al. 2021, Bozec et al. 2022).
Therefore, for the simulations presented here, the ReefMod-GBR model (Bozec et al.
2025) was run in parallel, with the same environmental forcings (i.e. same thermal
stress and cyclones), for 3,806 reefs across the Great Barrier Reef. From these
simulations, we extracted the predicted number of larvae arriving to each reef modelled
by C\~scape , retaining only the larvae coming from reefs external to the modelled
cluster. These ‘external larvae’ were distributed to C\~scape reef sites proportionally
based on the total site area, i.e., larger sites received more larvae. In the same way as
for larvae arising from within the cluster, these external larvae settled on the reef with a
probability dependent on their coral type (Table S1) and then were governed by the IPMs
and the conditions at the site they were assigned to.
As an example, when applying C\~scape to Great Barrier Reef case studies we took the
following steps:

Step 1
We used hydrodynamic model (SHOC, driven by RECOM—Relocatable Coastal
Model (https://research.csiro.au/ereefs/models/models-about/recom/, (Herzfeld 2009;
Steven et al. 2019), using a rectilinear grid with a spatial resolution of 200–250 m,
nested this within a subset of the 1 km grid hydrodynamic model (GBR-1 version 2.0), of
the Great Barrier Reef Marine Park (Steven et al. 2019). This setup provided hourly 2D
and 3D velocity fields at the fine spatial scale, while accounting for the larger scale
processes captured by the 1 km model. Detailed methods are available in (Ani et al.
2024). Hydrodynamic modelling was conducted for the period from October to January
for 2015, 2016 and 2017.

Step 2
Larval dispersal was simulated using OceanParcels (Delandmeter and Van Sebille
2019), a Lagrangian ocean analysis tool that can be used to create customisable
particle tracking simulations using velocity outputs from hydrodynamic models.
For the connectivity application the most likely spawning times and days were
identified, and particle tracking was simulated during this time. Therefore, we used the
hydrodynamic outputs for the 10-day period following three estimated annual mass-
spawning night in 2015 and 2016 and split-spawning in 2017 (Table 1). Split spawning
occurs when the annual reproductive event of a coral population is divided over two
consecutive months, instead of a single synchronised spawning event. Coral mass
spawning usually occurs around the spring-summer transition and peaks 4–6 days after
the full moon, but varies depending on the reef location, the timing of the full moon and
other environmental conditions. Spawning days were identified as: 2015 - November 30,
December 1 and 2; 2016 - November 18, 19 and 20; 2017 - November 8, 9 and 10,
December 8, 9 and 10. Passive particles were released from random locations within
the site polygons of each reef cluster (see fig 9. (Ani et al. 2024)) every 27 sec from 8:00
pm to 11:00 pm, at 2.25 m below the surface during each spawning day. In each of the
spatial polygons, 401 particles were released every spawning day. This equates to, for
example for Moore Reef Cluster, a total 133,934 of virtual larvae released within the
cluster domain every spawning day.

The particle tracking model was run for a duration of 10 days with a 3-minute time step
but driven by hourly water velocities from the hydrodynamic model. The released
particles were tracked over time, and their location was updated every 15 min until the
end of the simulation. Although water velocities were calculated on a grid resolution of
approximately 250 m, the Lagrangian particle tracking was not limited to a grid and
hence locations to be tracked at a sub grid-scale resolution.
Step 3 – Post processing
Larvae were assumed to be neutrally buoyant and competent to settle between 4 and
10 days after spawning. Processes such as larval mortality are highly variable and
poorly characterised. Here we followed assumptions in (Grimaldi et al. 2022, Ani et al.
2024). Based on data from larval rearing experiments and in-situ decreases in
abundances of larvae following spawning (Heyward et al. 2002; Gilmour et al. 2009,
Connolly and Baird 2010) we applied a constant daily mortality rate of 0.40 d−1
implemented across 15-minute timesteps. This equates to a mortality rate of
approximately 0.0053 per timestep (i.e. 0.5% of larvae are assumed to die during each
15-minute time-step) (Figure 7).
We developed the post-processing approach in (Ani et al. 2024) which assumed that
larvae settled immediately upon encountering the first suitable site polygon during the
competency window. The approach used here incorporates greater ecological realism
by accounting for both the stochastic nature of settlement and probabilistic mortality
throughout the competency period. Under this approach, larvae do not automatically
settle upon contact; instead, the probability that larvae successfully settle when
positioned over a reef site during the competency window was set at 0.01 per 15-minute
timestep. This settlement threshold was selected to reflect that not all larvae encounter
suitable micro-habitats or successfully transition from the water column upon first
contact with a reef area, and was loosely informed to give a cumulative settlement
probability that aligned with those presented in fig. 3 (Randall et al. 2024) for Acropora
species.

Step 4 – Transition probability matrix
The post-processed settlement data were used to compute a connectivity (or transfer
probability) matrix among sites for each night and year of spawning. Connection
strength between source and sink sites was defined as the proportion of larvae released
at a source site that successfully settled at a sink site. The sum of each row in the matrix
is ≤ 1, reflecting the total proportion of larvae released from a site that settle on one or
more other reef sites. In contrast, the sum of each column can exceed 1, as it
represents the cumulative arrival of larvae from multiple source sites: For example, a
sum of 1.5 would indicate that the total number of larvae arriving at the site in question
was 150% of the number of larvae released from any one site, and this might be a
collection point for larvae from many sites.
For the simulations in this study, we averaged connectivity matrices across the
spawning nights. We used data from three different years and cycled through these
years in the C\~scape simulations, except for the Lizard Island cluster. Due to extremely
low connectivity in two of the three years for this cluster, we used only the 2016 matrix
for Lizard Island.

![Larval survival and settlement dynamics modelled at 15-minute resoluti](images/fig-043-019.png)

***Figure 7.*** *Larval survival and settlement dynamics modelled at 15-minute resolution over a 10-day period under several scenarios. (a) Cumulative probability of a larva remaining alive, assuming a constant daily mortality rate of 40% from the time larvae are released. (b) Cumulative probability of settlement for larvae that are unable to settle during the first 3 days (pre-competency period) but can settle thereafter with a per-timestep settlement probability of 0.01 when they are above the simulated reef area. (c) Cumulative settlement probability for a scenario identical to (b), except larvae are presumed to be in the open ocean every second day after day 3, during which settlement cannot occur. (d) Cumulative settlement probability for a scenario where larvae spend days 5–8 off the reef (settlement prohibited) but are assumed to be above the reef on all other days. (e) and (f) show results for a scenario in which the initial larval cohort consists of 10 million individuals: (e) shows the expected number of larvae settling per 15-minute timestep (alive × settlement probability), and (f) shows the cumulative number of larvae settled across the 10-day period, integrating mortality and settlement processes across all timesteps. In all panels, settlement is possible only when larvae are assumed to be above reef habitat, mortality is applied continuously through time, and the x-axis represents days since release.*

![Connectivity as the probability that larvae spawned at one site are tr](images/fig-045-020.png)

***Figure 8.*** *Connectivity as the probability that larvae spawned at one site are transported, survive, and successfully settle at another. Values shown are the mean across the three modelled years, except for the Lizard Island Cluster, where only 2016 is shown due to extremely low connectivity in the other years. Left panels show histograms of non-zero transition probabilities (including self-recruitment) on a log₁₀ scale (the proportion of zero transitions which are not show here is given in the top right of the plot). Right panels visualise the relative strength of connections between sites. On the log₁₀ scale, probabilities can be interpreted as follows: if 10 million (1×10⁷) larvae are produced at a site, and the connectivity probability to another site is 1×10⁻⁶, then 10 larvae will successfully arrive and settle at the receiving site.*

---

[← Manual contents](README.md)

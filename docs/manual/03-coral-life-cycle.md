# Coral life cycle

*Reproduction, from fecundity through fertilisation to settlement.*

## Coral life cycle

Various parameters in Table S 1 relate to transitions in the coral life cycle. C\~scape is
designed to model the major life stages and the processes linking them; these are
categorised as fecundity, fertilisation, larval dispersal (connectivity), settlement,
survival and growth in the first year, and survival and growth in the continuous stage (Figure 4).

![A schematic representation of the coral life cycle as simulated in the](images/fig-013-005.png)

***Figure 4.*** *A schematic representation of the coral life cycle as simulated in the C\~scape framework. Major life stages (black-outlined rectangles) and the biophysical processes/parameters linking them (white-outlined rounded boxes). Three major spatial scales are represented by the large nested rectangular boundaries: the site scale, at which each coral population is simulated, the cluster scale (at which a cluster of reefs composed of several hundred sites is captured), and the region scale, which accounted for the influence of larvae from outside of the cluster simulated using C\~scape. Transitions between life stages are categorised into (A) size- dependent fecundity, (B) fertilisation of oocytes to larvae, (C) larval dispersal and connectivity at site and regional scales, (D) settlement, (E) survival and growth during the first year of life (subject to density- dependent mortality), and (F) survival and growth within the continuous stage of the IPM. Early life stage icons by Dean Tysdale.*

## Fecundity

Details of fecundity functions for the coral groups with detailed empirical data are in the
main text.

Given the limited and highly variable empirical data for massive Porites, we applied the
fecundity scaling relationships derived from Goniastrea/Platygyra. We adjusted the
Goniastrea/Platygyra function for massive Porites based on information in the literature
which suggested initial size of reproduction was 9 cm diameter (Rapuano et al. 2023).
For the Spawning Pocillopora we followed the calculated in (Tsounis and Edmunds
2016), to estimate reproductive output of 6,327±1,882 eggs cm-2 (range: 4,158–7,524).
These values were used to generate a truncated normal distribution to simulate egg
production across the size range, with maturity set at 12 cm diameter (Tsounis and
Edmunds 2016, Rapuano et al. 2023). For brooding Pocilloporidae, annual planulae
production was estimated by integrating monthly release data assuming a six-month

![Reproductive output as a function of colony size across coral types](images/fig-014-006.png)

***Figure 5.*** *Reproductive output as a function of colony size across coral types. Colony-level fecundity (total oocytes (or larvae in the case of the brooding coral) produced) as a function of colony diameter for the six coral types (modelled as log-colony area (cm2), shown in diameter for ease of interpretation). For tabular Acropora, corymbose Acropora, and massive Goniastrea/Platygyra, fecundity was estimated by integrating Bayesian hurdle models of oocyte density (oocytes per polyp as a function of colony area) with truncated normal distributions of polyp density (cm-2). For spawning Pocillopora, brooding Pocilloporidae and massive Porites, reproductive output was derived from parameters in the literature. Solid lines represent mean posterior predictions or the mean, and shaded areas indicate the 95% credible intervals.*

reproductive window. Assuming a mean mature colony size of 20 cm diameter (314
cm2), we derived a reproductive output of 68 larvae cm-2 (21,498±3,522 per colony).
Reproductive onset for this group was parametrised at 5 cm diameter.

## Fertilisation

Information of fertilisation success in broadcast-spawning corals suggested high
variability with limited field measurements. Estimates ranged from 5% to 95%
depending on taxa, sperm concentration, colony proximity, and hydrodynamic
conditions (Tsounis and Edmunds 2016, Dela Cruz and Harrison 2020, Mumby et al.
2024). For instance, Acropora millepora and A. tenuis showed fertilisation rates of \~8%
at low sperm concentrations, rising to >97% at higher densities (Dela Cruz and Harrison
2020). Similar variability was observed in merulinid species such as Favites colemani
(28.4% to 95.2%) and the Orbicella species complex (Levitan et al. 2014). We applied
mid-range fertilisation probabilities of 0.3 for Acropora species, 0.2 for spawning
Pocillopora and Goniastrea/Platygyra, and 0.1 for massive Porites.

To account for the arrival of settlers from external reef sources—for which we obtained
oocyte count data—we defined an additional parameter to describe the probability of
an external egg surviving to settlement. Within the Cscape framework, this was
captured in the connectivity modelling via a daily mortality (Figure 4); however, for
external larvae, we assumed a minimum travel time of seven days to reach the reef
cluster. Over this period, the same daily mortality rate of 0.4 was applied (0.6 7). The
resulting total probability for external settlement ranged from 0.0028 to 0.0084 across
the five spawning functional types, while brooding Pocilloporidae were assigned a value
of 0, assuming recruitment was primarily driven by internal or immediate local supply.

Survival and growth to 1-year old
To parameterise the growth to one-year old of newly settled recruits, we used data from
the juvenile quadrat monitoring. We selected data on individuals recorded within
juvenile quadrats (<30 mm diameter) in 2022 that were not present in 2021 for each of
the coral functional types and calculated the mean and standard deviation of these
values (see Figure 6, Table S1). These values were then used to form a normal distribution
to parameterise the size at which corals entered the continuous stage of the integral
projection models.

Benthic marine organisms typically exhibit Type III survivorship curves (Gosselin and
Qian 1997, Hunt and Scheibling 1997, Doropoulos et al. 2022), characterised by very
high mortality immediately following settlement which decreases as individuals
increase in size. Empirical studies on the GBR and globally report first-year survivorship
of <1% (Sato 1985, Babcock and Mundy 1996, Raymundo and Maypa 2004, Suzuki et al.
2024). However, recent studies on the GBR utilising various settlement substrates have
recorded higher mean survival rates; for instance, Acropora tenuis exhibited
proportional survival between 2-7% after approximately one year (Randall et al. 2021,
2023) and up to 2% (Doropoulos et al. 2019). Given the high spatial variation in post-
settlement mortality (Doropoulos et al. 2016, 2022), we parameterised the transition
from the discrete ‘settler’ state to the continuous stage of the integral projection models
using 2% (0.02) survival. This value reflects the consensus regarding the intense post-

![Size frequency distributions of newly observed coral recruits assumed ](images/fig-016-007.png)

***Figure 6.*** *Size frequency distributions of newly observed coral recruits assumed to be approximately 1-year old across six coral types. Data represent individuals recorded within juvenile quadrats (<30 mm diameter) in 2022 that were not present in 2021. Grey bars indicate the observed density of colony diameters (cm). Coloured lines represent a fitted normal distribution for each coral type, with corresponding mean and standard deviation (SD) values provided in the top-right corner of each panel. Functional types include tabular Acropora, corymbose/digitate Acropora, spawning Pocillopora, Goniastrea/Platygyra, massive Porites and brooding Pocilloporidae. This distribution was used to parameterise the size at which corals enter the continuous stage of the integral projection models.*

settlement bottleneck observed in the region while aligning with recent empirical
measurements, but we acknowledge high uncertainty in this parameter.

Calculation of density dependent mortality (juvenile cap)
To establish the juvenile density threshold (see main text), we calculated the 99th
percentile of juvenile counts (<5 cm diameter) observed across offshore reef clusters in
the EcoRRAP field surveys, resulting in a total maximum density of 88 juveniles m-2 of
available substrate. To partition this aggregate limit among the six modelled coral types,
we first determined the mean density of each group using field-derived transect data.
For the massive Porites group, we applied a correction factor by dividing the observed
Porites juvenile density by three; this adjustment accounts for the high prevalence of
encrusting and branching Porites morphologies in field datasets that do not align with
the massive growth forms simulated in the model. These adjusted densities were
subsequently converted into proportional ratios to reflect the relative taxonomic
composition of the juvenile community. By multiplying these proportions by the 88
juveniles m-2 aggregate threshold, we derived type-specific caps that preserve the
observed community structure within the model's ecological limits (Table S 1). This
approach ensured that the functional types collectively represent the broader coral
assemblage while remaining grounded in empirical density distributions.

---

[← Manual contents](README.md)

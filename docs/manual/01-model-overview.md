# Model overview

*What C\~scape is, and how a reef is divided into sites.*

## Overview

The C\~scape metacommunity modelling framework 44, combines coral demography
with heterogenous environmental conditions within and between reefs to simulate
spatially explicit coral metacommunity dynamics (Figure 1).

![Schematic representation of the C\~scape modelling framework](images/fig-002-002.png)

***Figure 1.*** *Schematic representation of the C\~scape modelling framework. C\~scape is applied to a reef or cluster of reefs. A reef is divided into multiple spatial units referred to as ‘sites’. A ‘population’ for each distinct coral type is modelled discretely at each site. Populations are connected as metapopulations with a connectivity matrix describing the probability of coral larvae moving among sites. Intrinsic population growth rates are determined for each coral type from integral projection models (IPMs) that describe the coral life cycle, enabling the projection of changes in each population of corals over an annual period from time t to time t+1. The IPMs contain discrete life states for coral eggs, larvae and settlers, as well as a continuous state across the size range of each coral type captured by 100 size classes. Sites have different depths, influencing the populations' exposure to temperature stress. Sites are assigned a value for the ‘coral habitat’, which specifies the maximum percentage total coral cover in a site; this value modulates community growth as the maximum is approached. Acute disturbances (temperature stress, cyclones and crown-of-thorns starfish outbreaks) affect coral populations by killing individuals as function of disturbance intensity.*

competition for space as a resource. (g) Disturbance-mortality functions are used to simulate site-specific
disturbance regimes, (h) fine-scale hydrodynamic and particle tracking modelling allows simulation of larvae
dispersal and links populations to metapopulations. (i) metacommunity trajectories are projected under
different disturbance scenarios or climate futures.

The C\~scape modelling framework combines coral demography with information on the
major processes that vary spatially within reefs and influence coral population growth and
mortality to simulate coral metacommunity dynamics (Figure 1).

![Schematised framework for scaling demography across spatial hierarchie](images/fig-001-000.png)

***Figure 2.*** *Schematised framework for scaling demography across spatial hierarchies into spatially explicit metacommunity projections under climate change. The workflow involves (a) collecting or collating empirical data across environmental gradients both within and among reefs for multiple types of coral (here, six, see Table S1); (b) analysing this empirical data across coral size, taxa and environmental or spatial covariates. (c) statistical regression models predict growth and survival and (d) a Bayesian framework tracks uncertainty in estimated vital rates. (e) Predictions are integrated with information on early life history to build site-specific integral projection models through which uncertainty in estimated vital rates can be propagated to population change. (f) Coral population and community growth are projected accounting for finite coral habitat and*

## Spatial units

C\~scape partitions reefs into numerous spatial units which form a mosaic of ‘site’
polygons. This partitioning is informed by high resolution maps of reef geomorphic
zonation and bathymetry (but users of C\~scape could develop other approaches to
this). Conditions are assumed to be homogeneous within each site, but variable
between sites.

In previous studies on the Great Barrier Reef, reef boundaries and geomorphic zones
were defined using a publicly available geomorphic zonation map for the GBR
(GBRMPA, 2021) 94, generated via machine learning (a random forest classifier) from
Sentinel-2 imagery (10 m pixels) and physical attributes (depth, slope, wave exposure),
with subsequent expert-driven contextual editing (Lyons et al., 2020), extending to \~20
m depth. Because different geomorphic zones are shaped by distinct environmental
conditions (Done, 1982), coral community composition and dynamics tend to be more
similar within a zone than between zones. We therefore only included zones expected to
have predominantly hard substrate suitable for coral growth—Reef Slope, Reef Crest,
Outer Reef Flat, and Sheltered Reef Slope—following the recommendations of 36.

To simulate spatially varying processes (e.g., connectivity, depth), each geomorphic
zone was partitioned into smaller units. We first pixelated zones into hexagonal cells
(\~20 m diameter) using the H3 geospatial indexing system (resolution 12) via the
package h3 (Cooley and Shao 2023). These hexagons were merged using a step-wise
spanning tree approach. Delaunay triangulation was employed to identify proximal
hexagons, bridging gaps between distant reef areas. Vertices were weighted based on
Euclidean distance and depth differences. A minimum spanning tree (MST) identified
the path that connected all hexagons while minimising depth variation (mst() function in
the sfnetworks package (Van der Meer et al. 2024) in R software). Finally, cluster
analysis divided hexagons into groups along the MST path using the skater package
(Turner et al. 2022). The goal was to obtain sites of similar area to the RECOM grid size
(used for connectivity and temperature downscaling within reefs) of approximately
62,500 m.

Sites were further characterised by overlaying polygons on a 10×10 m bathymetric map
(https://www.eomap.com/) to assign median depth. Waterflow intensity was assigned
from SWAN model outputs (Callaghan et al. 2015) (‘ubed mean’
https://espace.library.uq.edu.au/view/UQ:8246441). (Figure 3, 44) Benthic category maps
(Roelfsema et al. 2020) were used to calculate the actual proportion of 3D surface area
that is available for coral colonisation (Appendix 2.2.2, 44). In this mapping product,
each 10×10 m pixel is classified as one of four benthic categories: Sand, Rubble, Rock,
Coral/Algae. Site polygons were overlaid on the benthic map and the number of pixels of
each of the four categories were used to determine the proportion of suitable habitat for
corals by assuming Sand and Rubble were not appropriate substrates. Although each
10×10 m pixel is assigned a specific type of benthic cover48, this does not imply that
each pixel consists entirely of the assigned benthic type. Instead, this assignment
indicates the predominant cover within a given pixel (having largest proportional cover),
yet other benthic types could be present. Therefore, in this study we assumed that 90%
of any pixel classified as Coral/Algae or Rock was potential coral habitat, whereas pixels
classified as Sand or Rubble were assumed to only be 10% potential coral habitat.

Each site has a two-dimensional (2D) area according to the boundaries of its polygon.
However, many parts of a reef are sloping, and therefore may have larger area than
captured by the planar area. Therefore, a three-dimensional (3D) area was calculated
for each site using a “surface-to-horizontal-area ratio” derived from the slope value
estimated for each pixel. Slope was estimated by using a local gradient method (3×3 m
window) from the bathymetric map. The slope-adjusted surface area, i.e., 3D surface
area, was calculated using the trigonometric formula for all pixels within a site.

A3D = A2D / cos (slope)

where slope is expressed in radians.

The final 3D area per site was then calculated as the 2D area times the calculation of 2D
to 3D ratio based on the average slope of pixels.

For each of the four clusters, a variable number of sites was delineated (Figure 15; see also Fig. S4 in the paper) with total modelled reef areas within the four clusters ranging from 1812−4959
hectares. Once the characterisation of coral habitat is considered this translates to a
maximum possible coral cover that could theoretically be achieved on these reefs
ranging from 1432-2895 hectares.

![Characterisation of sites in the Great Barrier Reef case study cluster](images/fig-005-004.png)

***Figure 3.*** *Characterisation of sites in the Great Barrier Reef case study clusters. Reef clusters were selected across the north, central, and southern regions of the Great Barrier Reef (Fig. S4 in the paper). Case study regions are in descending latitudinal order in rows: Lizard Island Cluster and Moore Reef Cluster (North), Davies Reef Cluster (Central), and Heron Island Cluster (South). Each cluster is partitioned into reef sites, with columns illustrating the spatial distribution of key environmental variables: coral habitat (%), median depth (m); and waterflow intensity (m/s).*

---

[← Manual contents](README.md)

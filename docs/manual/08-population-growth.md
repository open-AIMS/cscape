# Population and community growth

*Competition for space, and how community growth is bounded.*

## Population and community growth and mortality

A community composed of six distinct coral types is simulated at each site, with each
represented as a population structured across 100 size classes and three discrete life
stages (eggs, larvae, and settlers). Population growth is modelled using Integral
Projection Models (IPMs), which capture size-specific vital rates (growth, survival and
fecundity). To simulate community-level interactions, density dependence is integrated
using ordinary differential equations, such that as space becomes limiting, the growth
rate of all coral types decreases (Cresswell et al. 2024).

The growth and vital rate transitions of coral populations were simulated using integral
projection matrices calculated from the Bayesian regressions for growth, survival and
fecundity, combined with the information on early life history discrete transitions. The
population state of each coral type ft at site i and time t was defined by the state variable
⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
$\vec{n}_{ft,i}$ (x, t) (Ellner and Rees 2006), which described the abundance of individuals across
discrete life stages (oocytes, larvae and settlers) and 100 size classes (the ‘continuous stage’,
0.25cm2 planar area to the maximum simulated coral colony area on the log-area scale, see
Table S2).

⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
$$\vec{n}_{ft,i}(x,t) = \left[\, n_{oocyte,t} \;\; n_{larvae,t} \;\; n_{settler,t} \;\; n_{1,t} \;\; n_{2,t} \;\; n_{3,t} \;\ldots\; n_{100,t} \,\right] \qquad (2)$$

Annual transitions in the population size structure and abundance were determined by
projection matrices, $\mathbf{IPM}_{ft,i,t}$ (x, y), which were coral type, site and time dependent.
Multiplication of the projection matrix with the state vector yields the population state
one year later:

⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
$$\vec{n}_{ft,i}(y,\,t+1) = \mathbf{IPM}_{ft,i,t}(x,y) \times \vec{n}_{ft,i}(x,t) \qquad (3)$$

Community-level dynamics are represented by applying density dependent space
limitation. The available space varies temporally and results in a reduction of positive
coral colony growth towards stasis as space becomes limiting (Miller et al. 2002, Rees
and Ellner 2009). Thus, IPMft,i,t, allowed for the modulation of vital rate transitions
based on available space at any given time, t. To facilitate this, total coral cover Ci,t, was
used as a time-dependent proxy for resource depletion. Coral cover is calculated at
each time step for each site by summing the product of colony abundance and mean
colony area across all size classes and functional types:
$$C_{i,t} = \sum_{ft=1}^{6} \sum_{n=1}^{100} n_{ft,i,t,n} \times a_{ft,n} \qquad (4)$$
Where $a_{ft,n}$ was the colony area corresponding to the nth size class for coral type ft, and
$n_{ft,i,t,n}$ was the specific element of the abundance vector describing the number of
colonies in that class. By modulating the projection matrices $\mathbf{IPM}_{ft,i,t}$ based on this total
cover, the transition from intrinsic to density-dependent growth at the community level
was captured. Specifically, to ensure a logistic growth shape emerged as the total coral
cover of the community approached carrying capacity $\kappa_i$, the growth transitions within
$\mathbf{IPM}_{ft,i,t}$ were adjusted by a site-specific scalar, $d_{i,t}$, where
$$d_{i,t} = \frac{\kappa_i - C_{i,t}}{\kappa_i - \left(\kappa_i \times \dfrac{Cc_{region}}{90}\right)} \qquad (5)$$

Where $Cc_{region}$ was the mean total coral cover across the original survey sites within
each GBR region (as per growth and survival regressions) from which the empirical vital
rate data were collected. This formulation recognised that the surveyed rates were likely
subject to some degree of space limitation at the time of survey; thus, the realised
growth was adjusted to an intrinsic rate before being scaled by the current site
conditions. The value of 90 represented the assumed carrying capacity (as a
percentage) of those original survey sites, used to normalise the observed cover $Cc_{region}$
relative to its maximum potential.

The scalar $d_{i,t}$ was implemented by modifying the internal structure of the growth sub-matrix
within $\mathbf{IPM}_{ft}$. Specifically, the probabilities of an individual growing into any larger size
class were multiplied by $d_{i,t}$. To ensure that these adjustments to growth rates did not
inadvertently alter survival probabilities, a constant column sum was maintained within the
matrix. Any change in growth probability caused by $d_{i,t}$ was redistributed to the diagonal
element of the matrix, representing the probability of remaining in the same size class.
Consequently, as a site approached carrying capacity, $d_{i,t}$ → 0, the IPM transitions shifted so
that individuals were more likely to persist in their current size class rather than increasing in
area. This mechanism ensured that the cumulative effect across all populations resulted in
community growth that followed a logistic trajectory, preventing the total coral cover from
exceeding the site-specific maximum, $\kappa_i$.

In addition to the modulation of adult growth, space limitation was applied to the recruitment
of new individuals to prevent juvenile densities from exceeding observed ecological limits
(Vermeij and Sandin 2008). This was achieved by imposing a coral type-specific cap on the
density of juveniles (0.5-5cm diameter) that could occupy the available benthic space at any
max
given site, $J_{ft}$. This cap was parameterised using the 99th percentile of juvenile counts
observed in empirical surveys (Table S1, Appendix 1.3). The maximum number of juveniles
max
permitted at a site at a given time, $n_{ft,i,t}$ was determined by multiplying this density cap by
the available benthic space:

$$n^{max}_{ft,i,t} = J^{max}_{ft} \times Area_i \times \left(\frac{\kappa_i - C_{i,t}}{100}\right) \qquad (6)$$

This cap was imposed via constraining the incoming coral settlers. Both new juveniles that
would result from timestep t’s incoming settlers and the juveniles already present at the start
max
of the timestep were summed. If this combined total exceeded the space-delimited cap, nft,i,t,
the number of successful settlers was reduced proportionally such that the cap would not be
exceeded. If the total coral cover met or exceeded the carrying capacity $\kappa_i$ < $C_{i,t}$ the number
of allowed new settlers was set to zero.

Three acute disturbances are included in the C\~scape framework: temperature stress
(as annual maximum Degree Heating Weeks), cyclones (as category 1-5), and
Acanthaster (c.f solaris) crown-of-thorns (COTS) starfish (as density per COTS size
classes). These act to kill a proportion of coral colonies within a site according to
disturbance-mortality functions (Cresswell et al. 2024) (Appendix 4.2).

To incorporate natural adaptation, we track coral abundance not only across size
classes but also across thermal tolerance classes, $\Delta DHW$, which represent deviations
from the population’s mean bleaching mortality response (Appendix 4.3). In this study
we set 14 discrete thermal tolerance classes $\Delta DHW = \{-5, -4, \ldots, 8\}$. Coral populations
were initialised across these classes with a sd = 1.91 informed from empirical data in
(Humanes et al. 2024). Corals within each thermal tolerance class retain the same
$\Delta DHW$ throughout their life cycle.

We incorporated tolerance class, $\Delta DHW$, into the bleaching mortality function (Bozec et
al. 2022), which effectively shifted the bleaching mortality curve along the x-axis, where
positive values ($\Delta DHW$ > 0) equate to higher resistance (reduced mortality) and negative
values ($\Delta DHW$ < 0) higher susceptibility (increased mortality) (Figure 19).

$$m_{\text{init},\,ft\_site} = w_{site} \cdot s_{ft} \cdot \frac{e^{\,0.17 + 0.35 \cdot \left(DHW_{site} - \Delta DHW\right)} - 1}{100} \qquad (7)$$

To allow for cross-generational selection the transmission of this phenotypic trait to the
next generation was modelled by applying a generalisation of the Breeder’s equation
(Lynch and Walsh 1998). The Breeder's equation predicts the selection differential (the
difference between the mean of the parental population and the mean of the breeding
individuals) of a given trait over one generation after selection based on a parameter the
trait's ‘narrow-sense heritability’ (Postma 2014, de Villemereuil et al. 2018). Narrow-
sense heritability (h2) has been investigated in many populations of organisms and
found to tend towards h2=0.3 for polygenic traits that are non-morphological and related
to fitness (Moore et al 2019) and so we used this value in the present study (Appendix
4.3).

---

[← Manual contents](README.md)

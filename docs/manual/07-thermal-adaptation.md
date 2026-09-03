# Selection for thermal tolerance

*How heat tolerance is inherited and selected on.*

## Selection for thermal tolerance

Cross-generational heritability of thermal tolerance was incorporated using phenotypic
variance, where an individual's thermal tolerance is defined as its deviation from the
population's mean response. This term acts as an offset within the thermal stress-
mortality function, such that individuals experience more or less mortality as a function
of their relative thermal tolerance. Individual corals retain their assigned tolerance class
from settlement to maturity and multigenerational transmission of this trait is modelled
using a modification of the Breeder’s equation.

Natural selection and adaptation are modelled using phenotypic variance rather than a
gene-based approach, due to the challenges of linking complex genetic models to
demographic frameworks (Van de Walle et al. 2025), and the limited availability of
specific genetic parameters for corals (Bairos‐Novak et al. 2021). To achieve this, the
C\~scape framework was updated so that, in addition to tracking the total abundance
individual corals in each of 100 size classes, the abundance was also tracked across a
set of thermal tolerance classes.

Previously, the model used a vector, ⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
$N_{ft,i,t}$ (Cresswell et al. 2024), representing the
number of corals of type ft across 100 size classes at site i and time t. We expanded this
into a two-dimensional matrix, allowing the model to track the number of corals across
early life stages (egg, larvae, settler) and size classes alongside thermal tolerance
classes.

Thermal tolerance was incorporated as a deviation from the population’s mean
bleaching mortality response. To parameterise the distribution of corals across thermal
tolerance classes, we used data from (Humanes et al. 2024) to extrapolate bleaching
mortality index (BMI) curves, which were a function of DHW, to 100% mortality—the
point at which BMI and the mortality curves used in C\~scape were comparable (see Figure 19). This resulted in a normal distribution with a mean of 0 and a standard deviation of
sd = 1.91 which was used for initialising the coral populations in C\~scape. As infinite
thermal tolerance is not realistic, we truncated the normal distribution to -8 and
+8DHW. Within this range we defined thermal tolerance classes as $\Delta DHW$ from the
mean, here utilising 14 discrete bins: $\Delta DHW = \{-5, -4, \ldots, 8\}$.

We incorporated tolerance class, $\Delta DHW$, into the bleaching mortality function (Bozec et
al. 2022), which effectively shifted the bleaching mortality curve along the x-axis, where
positive values ($\Delta DHW$ > 0) equate to higher resistance (reduced mortality) and negative
values ($\Delta DHW$ < 0) higher susceptibility (increased mortality) (Figure 19).

$$m_{\text{init},\,ft\_site} = w_{site} \cdot s_{ft} \cdot \frac{e^{\,0.17 + 0.35 \cdot \left(DHW_{site} - \Delta DHW\right)} - 1}{100}$$
In practice, this means that when a population within a given site and timestep
experiences thermal stress (as DHW), the corals in each thermal tolerance class will
have differing mortality probabilities.

Corals within each thermal tolerance class retain the same $\Delta DHW$ throughout their life
cycle. To allow for cross-generational selection the transmission of this phenotypic trait
to the next generation was modelled by applying the Breeder’s equation (Lynch and
Walsh 1998). The Breeder's equation predicts the selection differential (the difference
between the mean of the parental population and the mean of the breeding individuals)
of a given trait over one generation after selection based on a parameter the trait's
‘narrow-sense heritability’ (Postma 2014, de Villemereuil et al. 2018). We generalise this
principle over multiple generations.

Larvae are allocated to tolerance classes via a vector, ⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
Lft,i,t, which describes the
proportion of total larvae of coral type ft, at site i and year t within each class. This is
calculated as

⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
$$\vec{L}_{ft,i,t} = \vec{L}_{ft,i,t-1} + \vec{R}$$

With R⃑ being the transgenerational response to selection, analogous to the Breeder's
equation (Falkner and Mackay 1996, Lynch and Walsh 1998). We adjusted the Breeder's
equation such that we could use the actual frequency distribution of the offspring's
thermal tolerance, rather than calculating only the mean of a presumed normal
distribution. This allowed us to retain the true distribution of thermal tolerance
independent of normality and avoided making assumptions about the variance around
the mean across multiple generations under selection. Therefore, in our
implementation, R⃑ is expressed as a vector rather than a single value containing the
proportion of larvae in each thermal tolerance class.

The generational response is defined as:
$$\vec{R} = h^{2} \vec{S}$$

where $h^{2}$ is the narrow-sense heritability and $\vec{S}$ is the selection differential vector.

Narrow-sense heritability expresses how much of the trait is inherited by the offspring
and ranges from 0 (no trait transfer between parent and offspring) to 1 (100% of the trait
is transferred). Narrow-sense heritability (h2) has been investigated in many populations
of organisms and found to tend towards h2=0.3 for polygenic traits that are non-
morphological and related to fitness (Moore et al 2019). This fits within the available
reports (Bairos‐Novak et al. 2021) for corals so we used this value for all model
simulations in the present study.

![Bleaching Mortality Index as per (Humanes et al](images/fig-035-017.png)

***Figure 18.*** *Bleaching Mortality Index as per (Humanes et al. 2022) extrapolated to BMI=1 based on the C\~scape implementation of heat tolerance on the bleaching mortality curve. (Humanes et al. 2022) exposed 102 healthy adult colonies to a 30-day temperature stress experiment. Here we show the results for the mortality response of the 10% least heat tolerant corals (red, ΔDHW ± 95% confidence intervals) and the response for the 10% most heat tolerant corals (blue, ΔDHW ± 95% confidence intervals).The difference between the two responses ΔDHW=4.91 reflects the intrapopulation variability used to determine the thermal tolerance.*

The selection differential, S, is calculated as the difference in the distribution of thermal
tolerances before and after selection pressure is applied (i.e. at the beginning and end
of an annual timestep):

$$\vec{S} = \vec{L}_{ft,i,t+1} - \vec{L}_{ft,i,t}$$

where ⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
$\vec{L}_{ft,i,t}$ is the larval thermal distribution in the case thermal stress was not applied
(initial state), and L ⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
ft,i,t+1 is the provisional thermal tolerance distribution of the larvae
that would be generated by this year’s surviving adult population after all selection
⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑⃑
events have occurred ($N_{ft,i,t+1}$), assuming perfect heritability ($h^{2} = 1$). Utilising the
selection differential in this fashion allows there to be a carry-on effect of the initial
thermal tolerance distribution beyond the first year, slowing down selection and
accounting for multiple generations.

![Thermal stress (Degree Heating Weeks) mortality curve for tabular Acro](images/fig-036-018.png)

***Figure 19.*** *Thermal stress (Degree Heating Weeks) mortality curve for tabular Acropora for a site depth of 7 metres showing the mortality that would result for a coral in each of the 14 thermal tolerance classes which describe a shift from the original thermal tolerance where the thermal tolerance class is zero.*

---

[← Manual contents](README.md)

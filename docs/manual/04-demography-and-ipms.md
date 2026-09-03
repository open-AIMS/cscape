# Demography and IPMs

*Bayesian vital-rate regressions and the integral projection models built from them.*

## Bayesian regressions of vital rates

Growth and survival were derived from Bayesian regressions informed by \~10,000
annual measurements of coral colony growth and survival across gradients of the Great
Barrier Reef (GBR). Depth, seabed ‘waterflow intensity’, and geographic region were
included as covariates in these regressions, allowing growth and survival to vary
according to site-specific characteristics rather than remaining uniform across reefs.

## Integral Projection Models

Integral Projection Models (IPMs) were developed following (Cresswell et al. 2024). Vital
rates (growth, survival, and fecundity) were estimated for each coral type using
statistical regressions as a function of coral size (two-dimensional planar area), to
reflect known size-dependence (Hughes 1984). Building on principles explored by
(Boyce et al. 2006, Rees and Ellner 2009, Kayal et al. 2018, Cant et al. 2022), we
developed a spatially explicit framework where covariates describing local physical and
environmental characteristics were selected based on their expected influence on coral
growth and survival and their availability as spatial maps (Table S2).

In growth and survival regressions, site depth (m), modelled seabed waterflow intensity
(m.s-1) and GBR region were the main fixed environmental and spatial covariates (Table
S2), alongside initial coral size (planar area, cm2) and survey time (to allow
standardisation to 365 days). To account for regional differences in size-dependent vital
rates, an interaction between initial colony area and GBR region was incorporated.
Nested random intercepts (plot within site within reef) accounted for the hierarchical
sampling design (Appendix 1.2.2).
Growth was modelled as the log-transformed colony area at the end of the sampling
period using a Student t-distribution with an identity link; the standard deviation was
specified as a function of initial colony area to capture size-related heteroscedasticity.
Survival (binary) was modelled using a Bernoulli distribution with a logit link. A
combination of weakly and moderately informative priors was utilised (Appendix 1.2.2).
Intercept priors were derived from the median and median absolute deviation (MAD) of
the initial colony area, while other fixed effects were assigned weakly informative
normal priors centred at 0. Standard deviations of the random effects were assigned
Student t-priors (Appendix 1.2.2).

Fecundity was estimated as size-dependent, colony-level reproductive output (as
oocytes (eggs), or larvae). For taxa with sufficient empirical data (tabular Acropora,
corymbose/digitate Acropora and Goniastrea/Platygyra) this was calculated as the
product of polyp density (cm-2) and the number of oocytes per polyp. A hurdle model
was used for predicting the number of oocytes per polyp. The hurdle component, which
determined the probability of a polyp being fecund, was fit using a Bernoulli distribution
with a logit link. For fecund polyps, oocyte counts were modelled with a log link,
incorporating colony nested within species as random effects. To account for zero-
inflation and overdispersion a hurdle-Poisson was used for Acropora and hurdle-
Negative Binomial distribution for Goniastrea/Platygyra. Priors for these models were
informed by preliminary linear and generalised linear models to provide realistic
intercepts and slopes. Polyp density was assumed to be size-independent and was
assigned a normal distribution for each coral type, truncated to the minimum and
maximum observed values, from data in (Madin et al. 2023, Álvarez‐Noriega et al. 2016).
Uncertainty was propagated by integrating posterior draws of oocyte counts with polyp
densities (Cresswell et al. 2024).

For the remaining functional types, alternative estimation strategies were employed
based on literature-derived parameters (see Appendix 1.3.2).

All Bayesian regressions were implemented using Hamiltonian Monte Carlo in the brms
package (v.4.4.1 (Bürkner, 2017)) with Stan (Stan Development Team, 2023), using four
independent chains run for 4,000 iterations each. Following a 2,000-iteration warm-up,
a total posterior draw of 8,000 was retained per model. Convergence was verified by
ensuring all Rhat values were less than 1.01 and through visual inspection of trace plots
(Gelman and Rubin 1992). For the growth and survival models, predictive accuracy of
models with different combinations of variables depth, waterflow intensity, and GBR
region were assessed using the Leave-One-Out Information Criterion (LOOIC) via the
loo package (Vehtari et al. 2021) in R. While various reduced covariate combinations
were explored (Table S5 and S6), the full model was ultimately retained to ensure
theoretically-relevant predictors were integrated, if equivalent predictive capacity was
retained (equivalent Bayes R2 values). This approach facilitated a consistent
comparison across coral types. Although these regressions are based on a single year of
vital rate data, the established framework is designed to incorporate multi-year data as
they become available to enhance model robustness.

To provide flexibility in the types of questions that could be investigated about reef
functioning, multiple coral life stages are modelled explicitly, requiring parameterisation
of several discrete transitions linking these major life stages: fecundity, fertilisation,
larval dispersal, settlement, and post-settlement survival (Figure 4). These parameters
are detailed in Table S1, with the methodology for their estimation provided in Appendix
1.3.

Regressions and discrete stage transitions (Table S2, Appendix 1.3) were used to
compute integral projection matrices. Matrices represent transitions from state x (year
t) to state y (year t + 1), constructed from separate matrices for survival, s(x), growth
g(y, x), and reproduction and recruitment, r(y, x) (Shlesinger and Van Woesik 2021).

$$\mathbf{IPM}_{ft,i,t} = g(y,x)_{ft,i,t}\; s(x)_{ft,i,t} + r(y,x)_{ft,i,t} \qquad (1)$$

The integral projection matrices were constructed to be coral type (ft), site (i), and time
(t) dependent. The growth function considers both positive and negative growth (partial
mortality); fragmentation was not included as the target taxa were rarely noted to
fragment in the empirical datasets. To avoid potential eviction, corals predicted to grow
outside the defined size range (0.5 to 30-110 cm diameter) were allocated to the first or
final bins, respectively (Williams et al. 2012).

Survival, s(x), is the probability that an individual of size x at time t will be alive at time
t+1. Given large sample sizes are required to accurately quantify survival of long-lived
taxa (i.e. Goniastrea/Platygyra and massive Porites) we introduced a size-independent
survival cap of 97.5% to prevent implausibly high survival estimates (Edmunds et al.
2014, Precoda et al. 2018).

For further details on IPM application to ecological populations see (Ellner and Rees
2006, Rees and Ellner 2009, Coulson 2012, Elderd and Miller 2016), and for corals
specifically (Kayal et al. 2018, Shlesinger and Van Woesik 2021, Cant et al. 2022, Mulla
et al. 2024).

---

[← Manual contents](README.md)

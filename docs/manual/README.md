# C\~scape manual

C\~scape is a spatially explicit coral metacommunity model. It combines
size-structured coral demography with environmental variation within and between
reefs to project coral community dynamics under climate change and restoration
interventions.

This manual describes **how the model works and why it is built the way it is**.
For installing the package, filling in `ScenarioID.xlsx` and running
simulations, see the [main README](../../README.md).

## Start here

New to C\~scape? Read these three in order — they cover what the model is, what
it needs, and how it represents a coral.

1. **[Model overview](01-model-overview.md)** — what C\~scape simulates, and how
   a reef is divided into the sites that populations live on.
2. **[Coral types and input data](02-coral-types-and-data.md)** — the six coral
   functional types, and the field data behind their vital rates.
3. **[Coral life cycle](03-coral-life-cycle.md)** — reproduction, from fecundity
   through fertilisation and larval survival to settlement.

## How populations change

The engine: what makes a population grow, what connects it to its neighbours,
and what kills it.

4. **[Demography and IPMs](04-demography-and-ipms.md)** — Bayesian growth and
   survival regressions, and the integral projection models built from them.
5. **[Connectivity](05-connectivity.md)** — larval dispersal between sites, and
   how separate populations become a metapopulation.
6. **[Population and community growth](08-population-growth.md)** — competition
   for space, and how coral habitat bounds community growth.
7. **[Disturbances](06-disturbances.md)** — thermal stress, cyclones and
   crown-of-thorns starfish, and the mortality functions for each.
8. **[Selection for thermal tolerance](07-thermal-adaptation.md)** — how heat
   tolerance is inherited, and how disturbance selects on it.

## Changing the outcome

9. **[Interventions](10-interventions.md)** — coral deployment, fogging and
   cloud brightening.

## Reference

10. **[Model evaluation and outputs](09-evaluation-and-outputs.md)** — how the
    model was evaluated, and what a run produces.
11. **[References](11-references.md)** — full reference list.

---

## Reading this alongside the code

| Manual page | Where it lives in the package |
|-------------|-------------------------------|
| [Coral life cycle](03-coral-life-cycle.md) | `ipm_pred.R`, `taxa_loop.R` |
| [Demography and IPMs](04-demography-and-ipms.md) | `create_ipm.R`, `initialise_IPMpredict.R`, the `demog_inputs_*.rds` files |
| [Connectivity](05-connectivity.md) | `annual_loop.R`, the connectivity array |
| [Disturbances](06-disturbances.md) | `dhw_mortality.R`, `cots_mortality.R`, `cyclone_mortality.R` |
| [Selection for thermal tolerance](07-thermal-adaptation.md) | `HeatToleranceGroups`, `Heritability` and `Plasticity` in `ScenarioID.xlsx` |
| [Population and community growth](08-population-growth.md) | `site_loop.R` |
| [Interventions](10-interventions.md) | `intervention_setup.R` |

## Citing this work

See [Citation](../../README.md#citation-support-and-licence) in the main README.

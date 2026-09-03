# Coral types and input data

*The six functional types and the empirical data behind them.*

## Coral types and input datasets

The choice of coral types and the key taxa used to parameterise the demography of
these coral types was shaped by both data availability and the goal to represent distinct
common coral types on the GBR. We selected six coral types distinct in growth form,
life-history traits and susceptibility to disturbance: tabular Acropora,
corymbose/digitate Acropora, spawning Pocillopora, brooding Pocilloporidae,
Goniastrea/ Platygyra and massive Porites 67–69, Table S1).

Different datasets were used to determine the growth, survival and early life history
parameters for each coral type. The taxonomic resolution varied between datasets; for
example, data relating to settler or juvenile corals was not possible to obtain at the
taxonomic resolution matching selected coral types, in which case samples from
genera or families were selected for the six coral types (Table S1).

Growth and survival were investigated by synthesising two datasets collected at the
same locations but using different survey methodologies: the ‘photogrammetry dataset’
31,33,34
and the ‘juvenile coral dataset’ 40. Both datasets are part of a strategic program
targeting key gaps in ecological knowledge and represents one of the largest
demographic sampling efforts for coral reefs. The sampling design is nested with
juvenile quadrats (0.5 x 0.5 m) within survey plots (12 x 6 m), within sites (distributed
across habitats with different levels of seabed waterflow intensity and different depths),
nested within reefs and regions 31. Data was selected for seven reefs within three
offshore regions of the GBR (north, central and south, Fig. S4 in the paper) from the 2021-2022
monitoring period, a year during which no known major acute disturbances (bleaching,
cyclones or crown-of-thorns outbreaks) were recorded at the study reefs.

The photogrammetry dataset was built from high-resolution large-area orthomosaics
(\~72 m2) obtained with in-water photogrammetry surveys that were conducted at two
time points approximately 12 months apart, such that individual coral colonies and
their 2D planar area could be tracked across consecutive orthomosaics (for detailed
methods see 31–34. The juvenile coral dataset was generated from sampling within 0.5 x
0. 5m fixed-position quadrats which were selectively placed on areas with ≥1 juvenile
coral (<5cm) when deployed to increase sample size 40. Corals within the quadrats were
mapped in situ, taxon (to genera where possible) identified, and longest diameter
measured. The quadrats were initiated and resurveyed at the same time as the
photogrammetry.

The photogrammetry and the juvenile coral demography datasets were synthesised to
build a combined growth and survival dataset across the size range of the different coral
types. The diameter measurements in the juvenile coral dataset were transformed to an
estimate of 2D planar area, assuming the colonies were circles. Taxa for the six coral
types were selected for analysis. Corals from the juvenile dataset were generally <5 cm
diameter, while corals from the photogrammetry dataset were generally >5cm diameter.

A fecundity dataset was used from 69,70 to parameterise the production of eggs from the
two Acropora and the Goniastrea/ Platygyra coral groups. Data from the literature were
used for parameterising fecundity for the other three coral groups (Table S1, Appendix
1.3).

Density dependent processes influence the growth and survival of small corals such
that there are limits to the total observed coral juveniles of reefs 71. Data from belt
transect surveys conducted at the same locations from which the growth and survival
data were obtained was used to quantify the density of juvenile corals (<5 cm) per
available space (not covered by other organisms or unsuitable substrates like sand) at
each surveyed site from which a cap of the maximum number of juveniles was
calculated.

Alongside coral type and coral size, additional environmental and spatial covariates
were incorporated into the Integral Projection Models. The depth of each
photogrammetry site was determined by averaging substrate depth measurements
taken at 20 points (five measurements per each of four plots) and correcting them
relative to the Lowest Astronomical Tide. Photogrammetry sites were partitioned into
deep and shallow sites in the survey design, but sites varied in depth enough for this to
be included in regressions as a continuous variable (Table S2). A value for ‘seabed
waterflow intensity’ was also determined for each site. The site polygons were also
overlaid on a map of modelled seabed waterflow intensity 45 (‘ubed mean’ from the
SWAN model https://espace.library.uq.edu.au/view/UQ:8246441) to assign the median
seabed waterflow intensity per site. We elected to use ‘Ubed mean’, which is the mean
horizontal velocity at the seafloor, as this gives an indication of how much force water
movement at the seafloor exerts on corals, which may influence their growth and
survival via physical impact and through the transfer of nutrients from the water to the
corals 72.

{Some repeated here: synthesis}
Selecting six coral types required balancing multiple considerations. For computational
and complexity reasons we targeted a maximum of six coral types. We wanted these to
represent common coral types that occur on the Great Barrier Reef, and be distinct in
their growth form, vital rates, mode of reproduction and/or susceptibility to disturbance.
This required grouping some taxa that are known to have different traits. For example,
we combined corymbose and digitate Acropora corals despite evidence that these two
groups have different growth and mortality rates (with corymbose being faster growers
and with lower survival than digitate growth forms (Pratchett et al. 2015)).

Notably, certain important coral groups were not included, for example foliose corals,
branching Porites spp., or branching Acropora spp. thickets, due to difficulties in
distinguishing individuals for growth and survival monitoring and incorporation into
Integral Projection Models.

The corals were parameterised with a maximum size that was informed by the size
distribution of the colonies sampled for growth and survival and considering the
reported maximum size of these corals (coraltraits.org/). We avoided predicting outside
of the sampled sizes where possible, but in the case of massive Porites the maximum
size was increased such that the simulated corals better represented this group of
corals which are known to be long-lived with capacity to grow exceptionally large.

The six coral groups and relevant parameters are provided in Table S 1.

**Table S 1.** *Summary and description of six coral types modelled in the
C\~scape metacommunity model. Details of taxa selected for parameterisation,
specification of parameters relating to discrete transitions in the Integral
Projection Models, and other parameters such as disturbance susceptibility.*

### Description

| Coral group | Description | Source |
|---|---|---|
| **Tabular *Acropora*** | Colonies in the *Acropora* genus characterised by flat, table-like structures with horizontal growth and fused branches. | Pratchett et al. 2015; Althaus et al. 2015 |
| **Corymbose / Digitate *Acropora*** | Dense, bushy growth forms in the *Acropora* genus. | |
| **Spawning *Pocillopora*** | Dense, bushy growth forms of the *Pocillopora* genera that reproduce predominately via broadcast spawning — releasing eggs and larvae into the water column. E.g. *Pocillopora verrucosa*. | |
| ***Goniastrea* / *Platygyra*** | Domed mound-like, semi-spherical or spherical shaped colonies of the genera *Platygyra* and *Goniastrea*. | |
| **Massive *Porites*** | Domed mound-like, semi-spherical or spherical shaped colonies of the *Porites* genus, that can grow to large sizes (>>1 m diameter). | |
| **Brooding Pocilloporidae** | Dense, bushy growth forms in the *Pocillopora* genus that reproduce predominately via brooding, producing fertilized larvae whose offspring tend to settle relatively close to the parent colony. | |

### Taxa used for growth and survival — juvenile dataset

Source: Doropoulos et al. 2025b

| Coral group | Taxa | n growth | n survival |
|---|---|---:|---:|
| Tabular *Acropora* | *Acropora* spp. | 218 | 438 |
| Corymbose / Digitate *Acropora* | *Acropora* spp. | 281 | 438 |
| Spawning *Pocillopora* | *Pocillopora* spp. | 30 | 43 |
| *Goniastrea* / *Platygyra* | *Goniastrea* spp., *Platygyra* spp. | 27 | 33 |
| Massive *Porites* | *Porites* spp. | 150 | 214 |
| Brooding Pocilloporidae | *Pocillopora* spp., *Seriatopora* spp., *Stylophora* spp. | 76 | 130 |

### Taxa used for growth and survival — photogrammetry dataset

Source: Gordon et al. 2023

| Coral group | Taxa | n growth | n survival |
|---|---|---:|---:|
| Tabular *Acropora* | *A. anthocercis*, *A. clathrata*, *A. cytherea*, *A. sarmentosa*, *A. solitaryensis*, *A. hyacinthus* | 643 | 880 |
| Corymbose / Digitate *Acropora* | *A. cerealis*, *A. digitifera*, *A. gemmifera*, *A. humilis*, *A. latistella*, *A. millepora*, *A. nasuta*, *A. secale*, *A. tenuis*, *A. valida* ('corymbose' *Acropora* spp.<sup>c</sup>); 'digitate' *Acropora* spp.<sup>c</sup> | 2350 | 3039 |
| Spawning *Pocillopora* | *Pocillopora verrucosa*\*, *Pocillopora damicornis*\*, *Seriatopora hystrix*, *Stylophora pistillata* | 1129 | 1312 |
| *Goniastrea* / *Platygyra* | *Goniastrea* spp. and *Platygyra* spp., mainly *P. daedalea*, *P. sinensis*, *G. edwardsi*, *G. retiformis* | 814 | 876 |
| Massive *Porites* | *Porites lobata*, *P. australiensis*, *P. lutea*, *P. myrmidonensis*, *P. solida*, *P. murrayensis*, *P. mayeri* | 1595 | 1779 |
| Brooding Pocilloporidae | *Pocillopora damicornis*\*, *Pocillopora verrucosa*\*, *Seriatopora hystrix*, *Stylophora pistillata* | 1835 | 2232 |

### Other parameters

| Parameter | Tabular *Acropora* | Corymbose / Digitate *Acropora* | Spawning *Pocillopora* | *Goniastrea* / *Platygyra* | Massive *Porites* | Brooding Pocilloporidae | Source |
|---|---:|---:|---:|---:|---:|---:|---|
| Maximum modelled size (cm) | 110 | 50 | 30 | 50 | 80 | 30 | Madin et al. 2016 |
| Fertilisation to larvae (proportion) | 0.3 | 0.3 | 0.2 | 0.2 | 0.1 | 1 | Tsounis and Edmunds 2016; Dela Cruz and Harrison 2020 |

### Genera used to inform fecundity

Source: Álvarez-Noriega et al. 2016 (see [Coral life cycle](03-coral-life-cycle.md))

| Coral group | Genera |
|---|---|
| Tabular *Acropora* | *Acropora cytherea*, *A. hyacinthus* |
| Corymbose / Digitate *Acropora* | *Acropora nasuta*, *A. spathulata*, *A.* cf. *digitifera*, *A. humilis* |
| Spawning *Pocillopora* | *Pocillopora verrucosa* |
| *Goniastrea* / *Platygyra* | *Goniastrea pectinata*, *G. retiformis* |
| Massive *Porites* | *Goniastrea pectinata*, *G. retiformis* |
| Brooding Pocilloporidae | *Stylophora pistillata*, *Pocillopora damicornis* |

\* *P. damicornis* and *P. verrucosa* were included to boost sample size for
building growth and survival regressions in both the Brooding Pocilloporidae and
Spawning *Pocillopora* groups, although they are typically considered brooder and
spawners respectively. Other than for growth and survival regressions, these
groups were considered separately — i.e. for parameterising fecundity and
susceptibility to disturbances.

Fertilisation   0.3            0.3                  0.2         0.2             0.1             1             (Tsounis
to larvae                                                                                                     and
(proportion)                                                                                                  Edmunds
2016)
(Dela Cruz
and
Harrison
2020)

*P. damicornis and P. verrucosa were included to boost sample size for building growth and survival regressions in both
Brooding Pocilloporidae and Spawning Pocillopora groups although they are typically considered brooder and spawners,
respectively. However, other than for growth and survival regressions, these groups were considered separately (i.e. for
parameterising fecundity and susceptibility to disturbances).

Table S 1 continued. Summary and description of six coral types modelled in the C\~scape
metacommunity model. Details of taxa selected for parameterisation, specification of parameters
relating to discrete transitions in the Integral Projection Models and other parameters such as disturbance
susceptibility.
Coral group     Tabular         Corymbose/           Spawning          Goniastrea /       Massive Porites   Brooding         Source
Acropora        Digitate             Pocillopora       Platygyra                            Pocilloporidae
Acropora

External egg 0.0084             0.0084               0.0056            0.0056             0.0028            0                (Tsounis
to settler                                                                                                                   and
(proportion)                                                                                                                 Edmunds
2016)
(Dela Cruz
and
Harrison
2020)

Larval          0.4                                                                                         NA               Section
mortality                                                                                                                    2.2.3
(proportion                                                                                                                  Figure 7
per 24
(Heyward
hours)
et al. 2002,
Gilmour et
al. 2009,
Connolly
and Baird
2010)

Settlement      0.62 in the case where a simulated larvae is above reef substrate (i.e. above a C\~scape     NA               (Randall et
(proportion     site polygon)                                                                                                al. 2024)
per 24                                                                                                                       Figure 7
hours)

Survival to 1- 0.02 (2%) of settlers survive to transition from the discrete ‘settler’ state to the                          (Randall et
year old        continuous state of the Integral Projection Models.                                                          al. 2023)
coral                                                                                                                        (Suzuki et
(proportion)                                                                                                                 al. 2024)
(Doropoulo
s et al.
2022)

Mean and        1.8 (0.6)       1.8 (0.6)            1.4 (0.7)         1.4 (0.8)          1.5 (0.7)         1.5 (0.6)        Informed
standard                                                                                                                     by data in
deviation of                                                                                                                 Doropoulos
size at 1-                                                                                                                   et al 2025
year old
(sampled
from normal
distribution)
(cm
diameter)
Juvenile cap 23        23      12          10         7           12         Section
per m  2                                                                     1.3.5
available
space

Bleaching       1.6    1.3     0.4         0.3        0.3         2.1        (Ortiz et al.
susceptibilit                                                                2014,
y                                                                            Hughes et
al. 2018)

COTS            35.5   7.6     7.6         8.3        1.0         7.6        (Bozec et
susceptibilit                                                                al. 2025)
y

Cyclone         Yes    Yes     Yes         No         No          Yes        (Fabricius
susceptibilit                                                                et al. 2008)
y

---

[← Manual contents](README.md)

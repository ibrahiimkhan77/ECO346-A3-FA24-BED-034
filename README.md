# ECO346 Assignment 3 (Section B): remittances maps

Language: R (sf, dplyr, tidyr, readr, ggplot2, patchwork, svglite). Run `Rscript code/analysis.R` from the repository root; all data are read from the course repository inside the script. Figures are in `figures/` (SVG).

## Question 1: From a raw World Bank file to a world map

**1.1** The raw file has 266 distinct codes. Joining to the metadata matched all but 1 code (INX, which has no metadata row), and the join did not change the number of rows. Dropping codes with no Region removed 49 aggregates. **217 economies remain, and 174 have a value for 2023.**

**1.2** Map units (of 177) that receive a 2023 value: ISO_A3 = **141**, ISO_A3_EH = **143**, ADM0_A3 = **142**. The best key is ISO_A3_EH.

**1.3** Anti-join, map units with no World Bank code (ISO_A3_EH): Western Sahara, Falkland Islands, French Southern and Antarctic Lands, Taiwan, Antarctica, Northern Cyprus, Somaliland, Kosovo. Anti-join, World Bank economies with no map unit: 48 (47 after the recode), mostly small states and territories. The recoverable unit is **Kosovo**: Natural Earth has ISO_A3_EH = -99 but the World Bank uses XKX, so I recoded it. **Final number of map units with a value: 144.**

ISO_A3 holds the placeholder -99 for France and Norway, so they match no World Bank code; ISO_A3_EH fills them in. Many units still have no value: 7 have no World Bank row (e.g. Taiwan, Western Sahara, Somaliland), 26 have a row but no 2023 figure (e.g. Cuba, Iran, Afghanistan), and 47 World Bank economies are too small for the 1:110m map.

**1.4** Switzerland (CHE, row k = 34 of countries.csv): 2023 value = 0.379% of GDP. It has a map unit after the join.

**1.5** `figures/q1_remittances_2023_equal_earth.svg`

## Question 2: Projections change what a map says

**2.1** Share of total area (Antarctica excluded), by CONTINENT:

| Continent | Web Mercator (%) | Equal Earth (%) |
|---|---|---|
| Asia | 14.4 | 23.1 |
| Africa | 10.2 | 22.2 |
| North America | 34.6 | 18.1 |
| Europe | 31.1 | 17.1 |
| South America | 6.4 | 13.2 |
| Oceania | 3.3 | 6.3 |
| Seven seas (open ocean) | 0.0 | 0.0 |

**2.2** `figures/q2_mercator_vs_equal_earth.svg`

**2.3** A choropleth shades each area by a value, so areas must be true. Web Mercator stretches high latitudes: Europe takes 31.1% of mapped area (Equal Earth: 17.1%) while Africa shrinks to 10.2% (Equal Earth: 22.2%). Africa is really 1.3 times Europe's area, yet Mercator draws it at about 0.3 of Europe's size. Use an equal-area projection such as Equal Earth.

## Question 3: Mapping change

**3.1** Countries on the map with a change (value in both 2013 and 2023): **141** (167 World Bank economies have a change in total). Falls: **57**. Largest rise: **Nicaragua**, 16.34 pp (9.8% in 2013 to 26.2% in 2023). Largest fall: **Armenia**, -13.32 pp (19.7% to 6.4%). Focus country (Switzerland): 0.004 pp.

**3.2** `figures/q3_change_2013_2023_equal_earth.svg` (diverging red-blue palette, midpoint 0, limits -20 to +20).

**3.3** Zero is the natural break between a rise and a fall, so it must be the neutral colour: red means a fall, blue a rise. A midpoint elsewhere would colour countries with no change as gains or losses. If the two sides have unequal lengths, equal changes of opposite sign get different colour intensity, so one direction looks larger than it really is and the map misleads.

## Bonus

`figures/bonus_dorling_2023.svg` (answer in 80 words or fewer: write it after looking at the figure).

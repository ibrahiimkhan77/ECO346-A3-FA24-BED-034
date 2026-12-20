# ECO346 Assignment 3, Section B: Remittances, projections and change

#Ibrahim Khan Asif

Registration number: FA24-BED-034. Focus country: Switzerland (row 34 of countries.csv).
Language: R. Packages: sf, dplyr, tidyr, readr, stringr, ggplot2, patchwork, svglite, cartogram.
Code: `code/analysis.R`. Figures: `figures/` (SVG). Every file is read straight from the course repository inside the script.

---

## Question 1. From a raw World Bank file to a world map

### 1.1 Reading, reshaping and removing aggregates

I skipped the 4 note lines above the column names and turned the year columns into rows. The file has 266 codes and 66 years, which gives 17,556 country-year rows. I joined it to the metadata file on the country code. The join matched 265 of the 266 codes (INX has no metadata row) and did not change the number of rows (17,556 before and after). Aggregates have no Region, so I dropped every code with no Region. That removed 49 codes (the aggregates plus INX).

**217 economies remain, and 174 of them have a value for 2023.**

### 1.2 Joining 2023 to the map on three keys

| Key | Map units (of 177) that receive a value |
|---|---|
| ISO_A3 | 141 |
| ISO_A3_EH | 143 |
| ADM0_A3 | 142 |

The best key is ISO_A3_EH.

### 1.3 Anti-joins and the recode

Using ISO_A3_EH:

- Map units with no World Bank code (8): Western Sahara, Falkland Islands, French Southern and Antarctic Lands, Taiwan, Antarctica, Northern Cyprus, Somaliland, Kosovo.
- World Bank economies with no map unit: 48, mostly small states and territories (Aruba, Andorra, Bahrain, Singapore, Maldives and others).

One unit can be recovered by recoding its key: **Kosovo**. Natural Earth gives it ISO_A3_EH = -99 but the World Bank uses XKX. After recoding Kosovo to XKX, **144 map units have a value**.

Why ISO_A3 misses two large countries, and why many units still have no value:

> ISO_A3 holds the placeholder -99 for France and Norway, so they cannot match any World Bank code; ISO_A3_EH holds their real codes. Of the 33 units still without a value, 7 have no World Bank row at all (for example Taiwan, Western Sahara, Antarctica) and 26 have a row but no 2023 figure (for example Iran, Vietnam, Cuba). Separately, 47 small World Bank economies have no unit on the 1:110m map.

### 1.4 Focus country

Switzerland (CHE): 2023 value = **0.379% of GDP**. It has a map unit after the join (ISO_A3_EH = CHE).

### 1.5 Map of 2023 remittances

Equal Earth projection (EPSG:8857), Antarctica left out, sequential yellow-green-blue palette on a square-root scale because the values are very skewed. Gray areas have no data.

![Personal remittances received (% of GDP), 2023, Equal Earth](figures/q1_remittances_2023_equal_earth.svg)

---

## Question 2. Projections change what a map says

### 2.1 Share of total area by continent (Antarctica excluded)

| Continent | Web Mercator (%) | Equal Earth (%) |
|---|---|---|
| Asia | 14.4 | 23.1 |
| Africa | 10.2 | 22.2 |
| North America | 34.6 | 18.1 |
| Europe | 31.1 | 17.1 |
| South America | 6.4 | 13.2 |
| Oceania | 3.3 | 6.3 |
| Seven seas (open ocean) | 0.0 | 0.0 |

### 2.2 Web Mercator beside Equal Earth

![Remittances 2023: Web Mercator (left) and Equal Earth (right)](figures/q2_mercator_vs_equal_earth.svg)

### 2.3 Which projection should a choropleth use?

> A choropleth shades each area by a value, so the size of an area is part of the message and must be true. Web Mercator stretches land far from the equator: Europe gets 31.1% of the area and Africa only 10.2%, while in Equal Earth they get 17.1% and 22.2%. Africa is really about 1.3 times Europe, but Mercator draws it at about a third of Europe's size. A choropleth should use an equal-area projection such as Equal Earth.

---

## Question 3. Mapping change

### 3.1 Change in remittances, 2013 to 2023 (percentage points of GDP)

- Countries on the map with a change (value in both years): **141** (167 World Bank economies have a change in total).
- Countries showing a fall: **57**.
- Largest rise: **Nicaragua**, +16.34 pp (9.85% of GDP in 2013 to 26.18% in 2023).
- Largest fall: **Armenia**, -13.32 pp (19.71% in 2013 to 6.40% in 2023).
- Focus country, Switzerland: **+0.004 pp**.

### 3.2 Map of the change

Equal Earth projection, Antarctica left out. Diverging red-blue palette with the midpoint at 0 and limits of -20 to +20, so both sides have the same length. Gray areas have no value in 2013 or 2023.

![Change in remittances, 2013 to 2023, percentage points of GDP](figures/q3_change_2013_2023_equal_earth.svg)

### 3.3 Why the midpoint must be zero

> Zero is the only value that means no change, so it must sit at the neutral colour: red then means a fall and blue a rise. Any other midpoint would show countries with no change as gains or losses. If the two sides have different lengths, a rise and a fall of the same size get different colour strength, so one direction looks bigger than the other and the map misleads.

---

## Bonus. Dorling cartogram

Each country is a circle sized by its 2023 population (cartogram::cartogram_dorling, k = 5) and coloured by 2023 remittances (% of GDP), using the same colour scale as Question 1. Gray circles have no data.

![Dorling cartogram of 2023 remittances, circles sized by population](figures/bonus_dorling_2023.svg)

What it shows that the Question 1 map hides:

> Circle area shows population, so countries count by people, not land. India and China are the two biggest circles, but China is pale (0.1% of GDP) while India is not (3.4%). Countries with remittances of 5% of GDP or more cover 4% of the area map but hold about 12% of the population; countries under 1% cover 63% of the area but 41% of people. The gray no-data circles hold about 500 million people.

Shares are for the 170 map units (Antarctica excluded) that have a 2023 population in wdi_multi.csv.
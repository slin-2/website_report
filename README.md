# Sean Lin — Academic Portfolio Website

A Quarto website with three pages: homepage/bio, CV, and a GEOG 490 portfolio
case study of Palo Alto, California.

## Project structure

```
portfolio_site/
├── _quarto.yml          # site configuration and navigation
├── styles.scss          # Quarto theme (color palette, fonts)
├── styles.css           # additional custom styling (hero, cards, CV layout)
├── index.qmd            # homepage (bio, interests)
├── cv.qmd                # CV / resume page
├── portfolio.qmd        # Palo Alto demographic case study
├── data_prep.R          # one-time script to pull and save ACS data
├── data/                 # saved .rds files used by portfolio.qmd
├── files/
│   └── Sean_Lin_Resume.pdf
└── images/
    └── profile.jpg       # add your headshot here (180x180px recommended)
```

## Setup (run locally in RStudio)

1. Install required packages:

```r
install.packages(c("tidycensus", "tidyverse", "sf", "tigris",
                    "tmap", "scales", "quarto"))
```

2. Get a free Census API key at https://api.census.gov/data/key_signup.html
   and register it:

```r
library(tidycensus)
census_api_key("YOUR_KEY_HERE", install = TRUE)
```

3. Run the data prep script once to download and save ACS data:

```r
source("data_prep.R")
```

This creates `.rds` files in `/data` that `portfolio.qmd` reads from, so the
site renders quickly and doesn't re-query the Census API every time.

4. Add your headshot as `images/profile.jpg` (a square image, ~180x180px,
   works best for the circular crop on the homepage).

5. Render the site:

```bash
quarto render
```

or click "Render" in RStudio. Output goes to `/docs` (configured in
`_quarto.yml`), which can be published directly to GitHub Pages by setting
the repo's Pages source to the `/docs` folder on the `main` branch.

## Customization notes

- **Colors/fonts:** edit `styles.scss` ($body-bg, $link-color, etc.)
- **Navbar links:** edit `website.navbar.left` in `_quarto.yml`
- **CV content:** edit `cv.qmd` directly, or swap in a different resume PDF
  in `/files` and update the download link
- **Portfolio city:** to adapt `portfolio.qmd` for a different
  city/metro, change the `places()` filter and `county` codes in
  `data_prep.R`, then re-run it

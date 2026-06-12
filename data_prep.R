# =========================================================================
# data_prep.R
# Descriptive demographic and economic profile of the Portland-Vancouver-
# Hillsboro, OR-WA Metropolitan Statistical Area (MSA).
# Source: U.S. Census Bureau ACS 5-Year Estimates (2019-2023), via tidycensus
#
# NOTE: Run this script once locally (with a valid Census API key set via
# census_api_key("YOUR KEY", install = TRUE)) to generate the .rds files
# that portfolio.qmd reads from /data. This keeps the rendered site fast
# and avoids re-querying the Census API on every render.
# =========================================================================

library(tidycensus)
library(tidyverse)
library(sf)
library(tigris)

options(tigris_use_cache = TRUE)

# -------------------------------------------------------------------------
# 1. Geography
#    The Portland-Vancouver-Hillsboro, OR-WA MSA covers seven counties:
#      Oregon:     Clackamas, Columbia, Multnomah, Washington, Yamhill
#      Washington: Clark, Skamania
# -------------------------------------------------------------------------

msa_counties <- tribble(
  ~state, ~county, ~county_name,
  "OR",   "005",   "Clackamas",
  "OR",   "009",   "Columbia",
  "OR",   "051",   "Multnomah",
  "OR",   "067",   "Washington",
  "OR",   "071",   "Yamhill",
  "WA",   "011",   "Clark",
  "WA",   "059",   "Skamania"
)

# -------------------------------------------------------------------------
# 2. Variables of interest
#    - Total population
#    - Median household income
#    - Race/ethnicity composition
#    - Educational attainment (bachelor's degree or higher, 25+)
#    - Housing tenure and median home value / rent
#    - Commute mode share
# -------------------------------------------------------------------------

acs_vars <- c(
  total_pop      = "B01003_001",
  median_income  = "B19013_001",
  median_home    = "B25077_001",
  median_rent    = "B25064_001",
  white          = "B03002_003",
  black          = "B03002_004",
  native_am      = "B03002_005",
  asian          = "B03002_006",
  pac_islander   = "B03002_007",
  other_race     = "B03002_008",
  two_or_more    = "B03002_009",
  hispanic       = "B03002_012",
  total_25plus   = "B15003_001",
  bachelors      = "B15003_022",
  masters        = "B15003_023",
  professional   = "B15003_024",
  doctorate      = "B15003_025",
  owner_occ      = "B25003_002",
  renter_occ     = "B25003_003",
  drove_alone    = "B08006_003",
  carpool        = "B08006_004",
  transit        = "B08006_008",
  walked         = "B08006_015",
  bike           = "B08006_014",
  worked_home    = "B08006_017"
)

# -------------------------------------------------------------------------
# 3. Pull county-level data for the MSA (county-level summary table)
# -------------------------------------------------------------------------

county_data <- map2_dfr(msa_counties$state, msa_counties$county, function(st, co) {
  get_acs(
    geography = "county",
    variables = acs_vars,
    state = st,
    county = co,
    year = 2023,
    survey = "acs5",
    output = "wide"
  )
}) %>%
  mutate(
    county_name = str_trim(str_extract(NAME, "^[^,]+")),
    state_name  = str_trim(str_extract(NAME, "(?<=,).*"))
  )

# -------------------------------------------------------------------------
# 4. Pull tract-level data for mapping (population density, income, race)
# -------------------------------------------------------------------------

tract_data <- map2_dfr(msa_counties$state, msa_counties$county, function(st, co) {
  get_acs(
    geography = "tract",
    variables = acs_vars,
    state = st,
    county = co,
    year = 2023,
    survey = "acs5",
    geometry = TRUE,
    output = "wide"
  )
})

# -------------------------------------------------------------------------
# 5. Derived variables
# -------------------------------------------------------------------------

county_data <- county_data %>%
  mutate(
    pct_white     = whiteE / total_popE * 100,
    pct_black     = blackE / total_popE * 100,
    pct_asian     = asianE / total_popE * 100,
    pct_hispanic  = hispanicE / total_popE * 100,
    pct_native_am = native_amE / total_popE * 100,
    pct_two_plus  = two_or_moreE / total_popE * 100,
    pct_bachelors_plus = (bachelorsE + mastersE + professionalE + doctorateE) / total_25plusE * 100,
    pct_owner     = owner_occE / (owner_occE + renter_occE) * 100,
    pct_renter    = renter_occE / (owner_occE + renter_occE) * 100,
    pct_drove_alone = drove_aloneE / total_popE * 100,
    pct_carpool     = carpoolE / total_popE * 100,
    pct_transit     = transitE / total_popE * 100,
    pct_bike        = bikeE / total_popE * 100,
    pct_walked      = walkedE / total_popE * 100,
    pct_wfh         = worked_homeE / total_popE * 100
  )

tract_data <- tract_data %>%
  mutate(
    pct_white    = whiteE / total_popE * 100,
    pct_black    = blackE / total_popE * 100,
    pct_asian    = asianE / total_popE * 100,
    pct_hispanic = hispanicE / total_popE * 100,
    pct_bachelors_plus = (bachelorsE + mastersE + professionalE + doctorateE) / total_25plusE * 100,
    pop_density_sqmi = total_popE / (as.numeric(st_area(geometry)) / 2589988.11) # m^2 to sq mi
  )

# -------------------------------------------------------------------------
# 6. MSA-wide summary (population-weighted aggregate across counties)
# -------------------------------------------------------------------------

msa_summary <- county_data %>%
  summarise(
    total_pop      = sum(total_popE, na.rm = TRUE),
    median_income  = round(weighted.mean(median_incomeE, total_popE, na.rm = TRUE)),
    median_home    = round(weighted.mean(median_homeE, total_popE, na.rm = TRUE)),
    median_rent    = round(weighted.mean(median_rentE, total_popE, na.rm = TRUE)),
    pct_white      = round(weighted.mean(pct_white, total_popE, na.rm = TRUE), 1),
    pct_asian      = round(weighted.mean(pct_asian, total_popE, na.rm = TRUE), 1),
    pct_hispanic   = round(weighted.mean(pct_hispanic, total_popE, na.rm = TRUE), 1),
    pct_black      = round(weighted.mean(pct_black, total_popE, na.rm = TRUE), 1),
    pct_native_am  = round(weighted.mean(pct_native_am, total_popE, na.rm = TRUE), 1),
    pct_two_plus   = round(weighted.mean(pct_two_plus, total_popE, na.rm = TRUE), 1),
    pct_bachelors_plus = round(weighted.mean(pct_bachelors_plus, total_popE, na.rm = TRUE), 1),
    pct_owner      = round(weighted.mean(pct_owner, total_popE, na.rm = TRUE), 1),
    pct_renter     = round(weighted.mean(pct_renter, total_popE, na.rm = TRUE), 1),
    pct_drove_alone = round(weighted.mean(pct_drove_alone, total_popE, na.rm = TRUE), 1),
    pct_carpool     = round(weighted.mean(pct_carpool, total_popE, na.rm = TRUE), 1),
    pct_transit     = round(weighted.mean(pct_transit, total_popE, na.rm = TRUE), 1),
    pct_bike        = round(weighted.mean(pct_bike, total_popE, na.rm = TRUE), 1),
    pct_walked      = round(weighted.mean(pct_walked, total_popE, na.rm = TRUE), 1),
    pct_wfh         = round(weighted.mean(pct_wfh, total_popE, na.rm = TRUE), 1)
  )

# -------------------------------------------------------------------------
# 7. MSA boundary (combine county geometries for context map)
# -------------------------------------------------------------------------

or_counties <- counties(state = "OR", year = 2023, cb = TRUE) %>%
  filter(COUNTYFP %in% c("005", "009", "051", "067", "071"))

wa_counties <- counties(state = "WA", year = 2023, cb = TRUE) %>%
  filter(COUNTYFP %in% c("011", "059"))

msa_boundary <- bind_rows(or_counties, wa_counties)

# -------------------------------------------------------------------------
# 8. Save outputs for use in portfolio.qmd
# -------------------------------------------------------------------------

saveRDS(county_data, "data/county_data.rds")
saveRDS(tract_data, "data/tract_data.rds")
saveRDS(msa_summary, "data/msa_summary.rds")
saveRDS(msa_boundary, "data/msa_boundary.rds")

message("Data preparation complete. Files saved to /data.")

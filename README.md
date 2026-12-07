# Where Should Chicago Send Its Food Inspectors?

**Ruchira Biswal · Ruben Pacheco** · BUS 32120 · Final Project, December 2026

## Audience and question

A **City of Chicago public health manager** who has to decide where a limited number of food inspectors should go. Using five years of inspections (2021–2025), we ask what actually predicts a failed inspection:

1. Which types of establishments fail most often?
2. Should more inspectors go to restaurants, grocery stores, daycares or somewhere else?
3. Does the city's risk rating (Risk 1, 2, 3) predict failures?
4. Do places that failed before fail again?
5. Do places fail more after a long gap between inspections?
6. Do newer businesses or certain neighborhoods fail more?

We then build two logistic regression models that score each establishment's chance of failing, using only information known before the visit, so inspections can be ranked.

## Key findings

- **The risk rating doesn't predict failure.** Risk 1, 2 and 3 places all fail at 23–25%.
- **Track record does.** The fail rate rises from 22.5% with no past failures to 37.3% with three or more, and Risk 1 places not inspected for 2+ years fail 38.7% of the time.
- **Complaints are a strong signal.** Complaint visits fail more often than routine ones at every risk level; low-risk places fail 42.8% of the time after a complaint.
- **Neighborhood matters; business age doesn't.** Higher-poverty community areas fail at 28.0% vs. 20.5% in lower-poverty areas, across every type of establishment, and get fewer inspections per resident. New businesses are no riskier than established ones.
- **Ranking by our model** finds 28% of all failures in the top 20% of places, vs. 20% in random order (ROC-AUC 0.60 vs. 0.55 for the city's current inputs).

**Recommendation:** prioritize by inspection history, overdue Risk 1 places and complaints rather than by the risk label, and give higher-poverty neighborhoods closer attention.

## Files

| File | What it is |
|---|---|
| `Final_Project_Chicago_Food_Inspections_vF.ipynb` | Main analysis in Python: data download, data quality checks, feature engineering, EDA, models and conclusion |
| `Final-Chicago-Inspections.sql` | 11 commented SQL queries run in Snowflake (joins, window functions, group-bys, subqueries), with a summary of each output |
| `Final Project - Where Should Chicago Send Its Food Inspectors.pdf` | Slides from the in-class presentation |

## Data sources

All from the [City of Chicago Data Portal](https://data.cityofchicago.org), downloaded through its API:

| Dataset | ID | Used for |
|---|---|---|
| [Food Inspections](https://data.cityofchicago.org/d/4ijn-s7e5) | `4ijn-s7e5` | Main dataset: 89,498 inspections, 2021–2025 |
| [Business Licenses](https://data.cityofchicago.org/d/r5kz-chrr) | `r5kz-chrr` | How long each business has been operating (joined on license number) |
| [Boundaries – Community Areas](https://data.cityofchicago.org/d/igwz-8jzy) | `igwz-8jzy` | Placing each inspection in one of Chicago's 77 community areas (from latitude/longitude) |
| [ACS 5 Year Data by Community Area](https://data.cityofchicago.org/d/t68z-cikk) | `t68z-cikk` | Household income and population for each community area (2019–2023 estimates) |

The data files are not stored in this repository, because the business license table alone has over a million rows. The notebook downloads everything when it runs.

## How to run

1. Python 3 with `requests`, `pandas`, `numpy`, `matplotlib`, `geopandas`, `shapely`, `scikit-learn` and `openpyxl`.
2. Open the notebook and choose **Restart & Run All**. The first run downloads all four datasets (a few minutes, mostly the business licenses) and saves them as local files; later runs load those files instead.
3. Cell 5.14 exports three CSVs (`sql_inspections.csv`, `sql_licenses.csv`, `sql_neighborhoods.csv`). To reproduce the SQL, load them into Snowflake as the tables `INSPECTIONS`, `LICENSES` and `NEIGHBORHOODS` and run the `.sql` file.

The Data Portal is sometimes busy or briefly down. The download cells retry automatically; if one still fails, wait a few minutes and run that cell again.

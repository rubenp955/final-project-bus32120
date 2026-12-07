USE SCHEMA FOOD_INSPECTIONS.PUBLIC;


/* -------------------------------------------------------------------------------------
   Q1. Fail rate by facility group, with a citywide total           
   What: number of inspections, failures and fail rate for each facility group.
   How:  GROUP BY ROLLUP adds an extra row (facility_group = NULL) with the citywide total,
         so the groups and the overall rate come out of one query.
   Why:  the manager's first question is which types of places fail most (Question 1).
   Output: 12 rows. Liquor/tavern fails most (30.2%), then schools (26.0%) and grocery stores (24.7%);
           catering (18.0%), mobile food (19.7%) and daycares (19.8%) fail least. Citywide: 17,296 failures
           in 74,893 inspections (23.1%). Matches the pandas groupby in notebook cell 6.2.
   ------------------------------------------------------------------------------------- */
SELECT COALESCE(facility_group, 'ALL GROUPS') AS facility_group,
       COUNT(*) AS inspections,
       SUM(fail_flag) AS failures,
       ROUND(100 * AVG(fail_flag), 1) AS fail_rate_pct
FROM INSPECTIONS
GROUP BY ROLLUP (facility_group)
ORDER BY facility_group = 'ALL GROUPS', fail_rate_pct DESC;


/* -------------------------------------------------------------------------------------
   Q2. Fail rate by the city's risk rating and the reason for the visit   
   What: fail rate for every combination of risk level and inspection reason.
   How:  GROUP BY two columns; rows rated "All" have no risk level and are left out.
   Why:  tests whether the risk rating predicts failure (Question 3) and whether complaint
         visits fail more than routine ones in every risk level (Question 2).
   Output: 13 rows. Within every risk level, complaint visits fail most (Risk 1: 32.8%, Risk 2: 34.2%,
           Risk 3: 42.8%) and re-inspections least (11.1-11.8%). The highest rate in the table is
           low-risk places after a complaint (42.8%), so the reason for the visit says far more
           than the risk rating does. Routine canvass visits fail at 25.4% / 20.9% / 23.4% for
           Risk 1 / 2 / 3: no consistent pattern by risk level.
   ------------------------------------------------------------------------------------- */
SELECT risk_level, inspection_reason,
       COUNT(*) AS inspections,
       ROUND(100 * AVG(fail_flag), 1) AS fail_rate_pct
FROM INSPECTIONS
WHERE risk_level IS NOT NULL
GROUP BY risk_level, inspection_reason
HAVING COUNT(*) >= 100                
ORDER BY risk_level, fail_rate_pct DESC;


/* -------------------------------------------------------------------------------------
   Q3. Fail rate by neighborhood income level                         
   What: fail rate for inspections in lower-, middle- and higher-poverty community areas.
   How:  INNER JOIN each inspection to its community area's census data on community_name.
   Why:  Question 6: does where a place is located matter? Tells the manager whether to
         weigh neighborhood when scheduling.
   Output: 3 rows. Fail rate rises with neighborhood poverty: 20.5% in the 26 lower-poverty areas,
           24.0% in the 25 middle areas and 28.0% in the 26 higher-poverty areas. The lower-poverty
           areas also get more than twice as many inspections (37,617 vs 16,774). Matches notebook
           cell 6.23.
   ------------------------------------------------------------------------------------- */
SELECT n.income_band,
       COUNT(DISTINCT n.community_name)  AS community_areas,
       COUNT(*)                          AS inspections,
       ROUND(100 * AVG(i.fail_flag), 1)  AS fail_rate_pct
FROM INSPECTIONS i
JOIN NEIGHBORHOODS n
  ON i.community_name = n.community_name
GROUP BY n.income_band
ORDER BY fail_rate_pct;


/* -------------------------------------------------------------------------------------
   Q4. Fail rate by business age at the time of inspection            
   What: fail rate for businesses grouped by how long they had been licensed.
   How:  JOIN inspections to licenses on license number, then DATEDIFF between the
         business's first license date and the inspection date. A LEFT JOIN keeps
         unmatched inspections (mostly public schools, which have no city business license)
         as their own "No license record" group.
   Why:  Question 6: do newer businesses fail more? If so, new openings deserve early visits.
   Output: 6 rows. Business age doesn't matter: every age band fails at 22.5-24.0% (under 1 yr 22.6%,
           10+ yrs 22.5%). The 4,241 inspections with no license record, mostly public schools,
           fail at 26.7%. Matches notebook cell 6.20.
   ------------------------------------------------------------------------------------- */
WITH aged AS (
    SELECT i.fail_flag,
           DATEDIFF('day', TO_DATE(l.business_opened), TO_DATE(i.inspection_date)) / 365.25 AS age_years
    FROM INSPECTIONS i
    LEFT JOIN LICENSES l
      ON i.license_::INT = l.license_number
)
SELECT CASE WHEN age_years IS NULL THEN 'No license record'
            WHEN age_years < 1      THEN '1. Under 1 yr'
            WHEN age_years < 3      THEN '2. 1-3 yrs'
            WHEN age_years < 5      THEN '3. 3-5 yrs'
            WHEN age_years < 10     THEN '4. 5-10 yrs'
            ELSE                         '5. 10+ yrs' END AS age_band,
       COUNT(*)                         AS inspections,
       ROUND(100 * AVG(fail_flag), 1)   AS fail_rate_pct
FROM aged
GROUP BY age_band
ORDER BY age_band;


/* -------------------------------------------------------------------------------------
   Q5. Community area profile: inspections, residents, business age and fail rate  
   What: for each community area, inspections per 10,000 residents, average business age,
         share of low-income households and fail rate.
   How:  JOIN all three tables: inspections to neighborhoods (location) and to licenses (age).
   Why:  shows whether inspection effort follows population and where failures concentrate,
         for the manager's neighborhood-level planning.
   Output: 77 rows, one per community area. Fail rates range from 44.2% (Riverdale, only 77 inspections)
           to 6.3% (Oakland, 16 inspections); among larger areas, South Chicago (38.2%) is highest and
           O'Hare (9.7%) lowest. Across areas, the share of low-income households correlates with the
           fail rate (r = 0.51). Higher-poverty areas get fewer inspections per resident (median 190 per
           10,000 vs 240 in lower-poverty areas). Commercial hubs like the Loop (1,101 per 10k) and
           O'Hare (776) have few residents but many food businesses. Average business age is similar
           everywhere (about 7-10 years).
   ------------------------------------------------------------------------------------- */
SELECT n.community_name,
       n.population,
       n.pct_low_income,
       COUNT(*) AS inspections,
       ROUND(10000 * COUNT(*) / NULLIF(n.population, 0), 1) AS inspections_per_10k,
       ROUND(AVG(DATEDIFF('day', TO_DATE(l.business_opened), TO_DATE(i.inspection_date)) / 365.25), 1) AS avg_business_age_yrs,
       ROUND(100 * AVG(i.fail_flag), 1)AS fail_rate_pct
FROM INSPECTIONS i
JOIN NEIGHBORHOODS n
  ON i.community_name = n.community_name
LEFT JOIN LICENSES l
  ON i.license_::INT = l.license_number
GROUP BY n.community_name, n.population, n.pct_low_income
ORDER BY fail_rate_pct DESC;


/* -------------------------------------------------------------------------------------
   Q6. Days since each establishment's previous inspection           
   What: for every inspection, the date of the same establishment's previous inspection and
         the gap in days; then the fail rate by gap length.
   How:  LAG(inspection_date) OVER (PARTITION BY license_ ORDER BY inspection_date) looks back
         one row within each license's history. This recreates Python's days_since_last
         (cell 5.4) in SQL, which also checks it.
   Why:  Question 5: do places fail more after a long gap? Re-inspections are excluded because
         they follow a failure within days and would distort the short-gap group.
   Output: 6 rows. Inspections within 3 months of the previous one fail least (17.8%); after that the
           rate is flat at 26.1-28.4% however long the gap. Establishments seen for the first time in
           our data fail at 28.8%, among the highest. Matches Python's days_since_last (cells 5.4-5.7),
           confirming the calculation.
   ------------------------------------------------------------------------------------- */
WITH gaps AS (
    SELECT inspection_id, license_, inspection_date, inspection_reason, fail_flag,
           LAG(TO_DATE(inspection_date)) OVER (PARTITION BY license_
                                               ORDER BY inspection_date, inspection_id) AS previous_inspection
    FROM INSPECTIONS
    WHERE license_ IS NOT NULL
)
SELECT CASE WHEN previous_inspection IS NULL                                        THEN '0. First in data'
            WHEN DATEDIFF('day', previous_inspection, TO_DATE(inspection_date)) <= 90  THEN '1. Under 3 months'
            WHEN DATEDIFF('day', previous_inspection, TO_DATE(inspection_date)) <= 180 THEN '2. 3-6 months'
            WHEN DATEDIFF('day', previous_inspection, TO_DATE(inspection_date)) <= 365 THEN '3. 6-12 months'
            WHEN DATEDIFF('day', previous_inspection, TO_DATE(inspection_date)) <= 730 THEN '4. 1-2 years'
            ELSE                                                                         '5. Over 2 years' END AS gap_band,
       COUNT(*)                         AS inspections,
       ROUND(100 * AVG(fail_flag), 1)   AS fail_rate_pct
FROM gaps
WHERE inspection_reason <> 'Re-inspection'
  AND TO_DATE(inspection_date) >= '2022-01-01'   
GROUP BY gap_band
ORDER BY gap_band;


/* -------------------------------------------------------------------------------------
   Q7. Do places that failed before fail again?                       
   What: for every inspection, how many times the same establishment had failed before it;
         then the fail rate by number of past failures.
   How:  SUM(fail_flag) OVER (... ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) is a
         running count of earlier failures that stops before the current row, so an
         inspection's own result is never counted. Computed over all inspections, then
         filtered to the comparison group.
   Why:  Question 4, the strongest signal in our analysis: track record predicts failure.
   Output: 4 rows. Fail rate rises with every past failure: 24.6% with none, 27.1% with one, 30.9% with
           two and 37.3% with three or more. The "0" group includes 9,710 first-time inspections
           (28.8%, see Q6); without them it is 22.5%, matching notebook Question 4. Total 47,124
           inspections, the same as the model dataset in cell 7.2.
   ------------------------------------------------------------------------------------- */
WITH history AS (
    SELECT inspection_id, inspection_date, inspection_reason, fail_flag,
           COALESCE(SUM(fail_flag) OVER (PARTITION BY license_
                                         ORDER BY inspection_date, inspection_id
                                         ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) AS past_failures
    FROM INSPECTIONS
    WHERE license_ IS NOT NULL
)
SELECT CASE WHEN past_failures >= 3 THEN '3+' ELSE TO_VARCHAR(past_failures) END AS past_failures,
       COUNT(*)                         AS inspections,
       ROUND(100 * AVG(fail_flag), 1)   AS fail_rate_pct
FROM history
WHERE inspection_reason <> 'Re-inspection'
  AND TO_DATE(inspection_date) >= '2022-01-01'
GROUP BY 1
ORDER BY 1;

/* -------------------------------------------------------------------------------------
   Q8. Ranking community areas by fail rate                            
   What: every community area with at least 200 inspections, ranked from highest to lowest
         fail rate, with how far each is from the average area.
   How:  RANK() OVER (ORDER BY fail rate DESC) ranks the areas; AVG(...) OVER () with an empty
         window gives the average area's fail rate on every row for the comparison.
   Why:  gives the manager a ranked list of neighborhoods to weight when scheduling.
   Output: 72 community areas with 200+ inspections; the average area fails at 24.0%. Top 5 are all on
           the South / Far Southeast Side: South Chicago (38.2%, +14.2 points), Avalon Park (36.0%),
           Auburn Gresham (34.1%), East Side (33.3%) and West Pullman (31.5%). Lowest: O'Hare (9.7%,
           -14.3), Garfield Ridge (15.7%), Hyde Park and Jefferson Park (16.3%). RANK gives ties the
           same rank (Roseland and Armour Square are both 6th).
   ------------------------------------------------------------------------------------- */
WITH area_rates AS (
    SELECT community_name,
           COUNT(*)                        AS inspections,
           ROUND(100 * AVG(fail_flag), 1)  AS fail_rate_pct
    FROM INSPECTIONS
    WHERE community_name IS NOT NULL
    GROUP BY community_name
    HAVING COUNT(*) >= 200
)
SELECT RANK() OVER (ORDER BY fail_rate_pct DESC)                     AS fail_rank,
       community_name,
       inspections,
       fail_rate_pct,
       ROUND(fail_rate_pct - AVG(fail_rate_pct) OVER (), 1)          AS points_vs_avg_area
FROM area_rates
ORDER BY fail_rank;

/* -------------------------------------------------------------------------------------
   Q9. Establishments that fail more often than the city as a whole    
   What: establishments with at least 4 inspections whose own fail rate is at least double
         the citywide fail rate.
   How:  a scalar subquery computes the citywide fail rate once; HAVING compares each
         establishment's rate against it.
   Why:  a concrete "repeat offender" list the manager can hand to inspectors.
   Output: 824 establishments with 4+ inspections fail at double the citywide rate (46.2%+); the top 50
           are shown. They fail at 64.7-80%. Schools are overrepresented (11 of the top 50, mostly
           South Side public schools), along with grocery and convenience stores (7). The most
           persistent: Montessori of Englewood (18 inspections, 72.2% failed) and Su Nueva Casa del
           Gallo Bravo (17, 64.7%). Rates include re-inspections, so places that keep failing their
           follow-ups rank highest.
   ------------------------------------------------------------------------------------- */
SELECT license_,
       MAX(dba_name) AS establishment,
       MAX(facility_group) AS facility_group,
       MAX(community_name) AS community_name,
       COUNT(*) AS inspections,
       ROUND(100 * AVG(fail_flag), 1) AS fail_rate_pct
FROM INSPECTIONS
WHERE license_ IS NOT NULL
GROUP BY license_
HAVING COUNT(*) >= 4
   AND AVG(fail_flag) >= 2 * (SELECT AVG(fail_flag) FROM INSPECTIONS)
ORDER BY fail_rate_pct DESC, inspections DESC
LIMIT 50;

-- How many establishments qualify in total (same rule as Q9, without the 50-row limit)
SELECT COUNT(*) AS repeat_failers
FROM (SELECT license_
      FROM INSPECTIONS
      WHERE license_ IS NOT NULL
      GROUP BY license_
      HAVING COUNT(*) >= 4
         AND AVG(fail_flag) >= 2 * (SELECT AVG(fail_flag) FROM INSPECTIONS));

/* -------------------------------------------------------------------------------------
   Output: 824 establishments with 4+ inspections fail at double the citywide rate (46.2%+)
   ------------------------------------------------------------------------------------- */

/* -------------------------------------------------------------------------------------
   Q10. Overdue high-risk establishments                              
   What: Risk 1 establishments whose most recent inspection was more than 2 years before the
         end of the data, with how many times they failed.
   How:  a subquery in FROM finds each establishment's last inspection date and failure
         count; a second scalar subquery finds the last date in the data.
   Why:  Risk 1 places left 2+ years fail 38.7% of the time (Question 5), so this is a
         ready-made priority list.
   Output: 2,831 Risk 1 establishments were not inspected in the last 2 years of the data (last visits:
           944 in 2021, 897 in 2022, 990 in 2023). 1,144 of them (40%) had failed at least once and 85
           had failed 3+ times (top: Silli Kori, West Town, 8 failures, last seen Nov 2022). 86% are
           restaurants, concentrated downtown (Near North Side 304, Loop 221). Many have likely closed;
           the next step is to keep only those with an active license.
   ------------------------------------------------------------------------------------- */
SELECT last_visit.license_,
       last_visit.establishment,
       last_visit.facility_group,
       last_visit.community_name,
       last_visit.last_inspection,
       last_visit.past_failures
FROM (
    SELECT license_,
           MAX(dba_name)                  AS establishment,
           MAX(facility_group)            AS facility_group,
           MAX(community_name)            AS community_name,
           MAX(TO_DATE(inspection_date))  AS last_inspection,
           SUM(fail_flag)                 AS past_failures
    FROM INSPECTIONS
    WHERE license_ IS NOT NULL AND risk_level = '1 High'
    GROUP BY license_
) AS last_visit
WHERE last_visit.last_inspection < DATEADD('day', -730, (SELECT MAX(TO_DATE(inspection_date)) FROM INSPECTIONS))
ORDER BY last_visit.past_failures DESC, last_visit.last_inspection;


/* -------------------------------------------------------------------------------------
   Q11. Neighborhoods with above-median fail rates and their business mix   [SUBQUERY with IN]
   What: facility-group breakdown of inspections in community areas whose fail rate is above
         the median community area.
   How:  the inner subquery computes each area's fail rate and keeps those above the median
         (MEDIAN over the area rates); the outer query filters inspections with IN.
   Why:  checks whether high-failure neighborhoods simply have more of a high-failure type of
         business (for example, more groceries), or whether places fail more there across types.
   Output: 10 facility groups. In community areas with above-median fail rates, every type fails more
           than its citywide rate (Q1): restaurants 27.6% vs 23.0%, grocery stores 29.8% vs 24.7%,
           schools 30.5% vs 26.0%, daycares 23.4% vs 19.8%. So high-failure neighborhoods are not just
           a different mix of businesses: the same kinds of places fail more there.
   ------------------------------------------------------------------------------------- */
SELECT facility_group,
       COUNT(*)                          AS inspections,
       ROUND(100 * AVG(fail_flag), 1)    AS fail_rate_pct
FROM INSPECTIONS
WHERE community_name IN (
        SELECT community_name
        FROM (SELECT community_name, AVG(fail_flag) AS area_rate
              FROM INSPECTIONS
              WHERE community_name IS NOT NULL
              GROUP BY community_name) AS rates
        WHERE area_rate > (SELECT MEDIAN(area_rate)
                           FROM (SELECT AVG(fail_flag) AS area_rate
                                 FROM INSPECTIONS
                                 WHERE community_name IS NOT NULL
                                 GROUP BY community_name) AS all_rates)
      )
GROUP BY facility_group
HAVING COUNT(*) >= 100
ORDER BY fail_rate_pct DESC;
# UK House Prices 2026: SQL + Power BI

I wanted a project that used real UK data from start to finish, so I took the HM Land Registry Price Paid data for 2026 (every house sale in England and Wales from January to August), loaded it into MySQL, cleaned and analysed it with SQL, and built an interactive dashboard in Power BI.

![Dashboard](dashboard.png)

## What I wanted to find out

- How much do prices differ between detached, semi-detached, terraced and flats?
- How have prices moved month to month this year?
- Which areas are the most expensive compared with the national average?

## The data

[HM Land Registry Price Paid Data](https://www.gov.uk/government/statistical-data-sets/price-paid-data-downloads), 2026 file, covering sales registered between 1 January and 28 August 2026. The raw file has 386,238 transactions. It's not included in this repo because of its size, but it's free to download from the link above.

## How I built it

**Loading.** I created a table in MySQL and imported the CSV with `LOAD DATA`. All 386,238 rows loaded with no errors or skipped rows.

**Cleaning.** Before analysing anything, I checked the price range and the categories in the data. The prices ran from £100 to £217 million, so it clearly needed some work:

- I removed 55,113 category B transactions. These are things like repossessions, buy-to-let purchases and transfers to companies, which aren't normal home sales and would skew the averages.
- I removed the "Other" property type. When I checked, every one of those 11,823 sales was already category B, so this step didn't remove anything extra, but I kept it in for clarity.
- I removed one sale at £800, which was clearly an error.
- I kept the 114 sales over £5 million. They looked like genuine high-end homes, and removing real data just because it's extreme didn't feel right. Instead, I added the median price alongside the average so their effect is visible.

That left **331,124 sales** in a `clean_sales` view.

**Analysis in SQL.** All the queries are in `house_prices.sql` with the results noted next to each one. They include:
- a join to a lookup table to turn property type codes (D, S, T, F) into readable names
- aggregations by month, property type and county
- a subquery to find the counties where the average price is above the national average
- a `LAG` window function to calculate the month-on-month change in average price

**Dashboard in Power BI.** I exported the cleaned data and built a one-page dashboard with KPI cards, an average vs median trend line by month, the share of sales by property type, and average price comparisons by property type and county. Slicers let you filter by property type or county, and every chart updates together. I checked the dashboard figures against my SQL output to make sure they matched.

## What I found

- **Detached homes averaged £499K**, roughly 1.7 times the price of a terraced house (£300K). Flats (£289K) came out close to terraced homes, probably because so many flats are in London, which lifts their average.
- **Semi-detached homes were the most common sale** (about 101K, or 30% of all sales), followed by terraced (29%) and detached (25%). Flats made up just 16%.
- **Average prices dropped about 6.6% between January and May** (£369K to £345K), then climbed back to £363K by August.
- **Greater London averaged £649K**, about 1.8 times the national average of £355K. Every county in the top 10 is in London or the South East.
- **The median (£290K) is well below the average (£355K).** A relatively small number of very expensive sales pull the average up, so the median gives a better picture of what a typical home costs.

![Greater London view](dashboard_london.png)
*The same dashboard filtered to Greater London: 33,057 sales, an average of £649K and a median of £512K. The mix of homes is very different from the national picture. Flats make up about half of London sales (49.5%) and detached homes under 5%, and London detached homes averaged almost £1.2 million.*

## Things to keep in mind

- **August looks low** (about 17K sales compared with 40 to 50K in other months). This is because sales take a few weeks to be registered, not because the market slowed down.
- **New builds seem under-recorded** in this extract (only 557), so I didn't draw conclusions from the new build comparison.
- **Some counties have very few sales.** The Isles of Scilly had just 9, so averages for small areas like that aren't reliable.

## Files

- `house_prices.sql`: every query, from creating the table to the final analysis
- `house_prices.pbix`: the Power BI dashboard
- `dashboard.png` and `dashboard_london.png`: screenshots of the dashboard

## Tools

MySQL 8.0, MySQL Workbench, Power BI Desktop

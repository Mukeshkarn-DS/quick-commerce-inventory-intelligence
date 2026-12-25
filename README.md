# Quick Commerce Store Operations & Inventory Intelligence

A business-focused analytics project investigating inventory accuracy, stock discrepancies, shortage and surplus patterns, and estimated discrepancy value across a fictional quick-commerce store network.

> **Dataset notice:** This project uses synthetic data for learning and portfolio demonstration. It does not represent the performance, systems or confidential records of any real employer or business.

## Business problem

Quick-commerce operations depend on reliable inventory records. Differences between system-recorded quantities and physical counts can affect stock visibility, replenishment decisions and store operations.

**Core question:** Where are inventory discrepancies concentrated across stores, products, categories and audit dates, and what is their estimated cost value?

## Objectives

- Measure record-level inventory accuracy across stores.
- Identify stores and SKUs with frequent or high-magnitude discrepancies.
- Separate shortage observations from surplus observations.
- Compare discrepancy frequency and quantities across product categories.
- Estimate the cost value associated with cumulative shortage and surplus observations.
- Build an interactive Power BI report for business stakeholders.
- Document limitations and evidence needed for root-cause analysis.

## Dataset

The synthetic dataset contains **1,000 audit observations**, **10 fictional stores**, **100 SKUs**, and **30 audit dates from 1–30 November 2026**.

Main PostgreSQL table: `inventory_audit_clean`.

| Field | Description |
|---|---|
| `audit_id` | Unique audit observation identifier |
| `audit_date` | Audit date |
| `store_id` | Fictional store identifier |
| `sku_id` | Product/SKU identifier |
| `product_name` | Product description |
| `category` | Product category |
| `system_qty` | Quantity recorded in the inventory system |
| `physical_qty` | Quantity recorded during physical counting |
| `unit_cost` | Assumed unit cost for estimated-value calculations |

All monetary values use **USD ($)** as the synthetic dataset's reporting convention.

## Tools

- **Excel and Power Query** — initial inspection, cleaning and data-quality checks.
- **PostgreSQL** — database storage, SQL analysis and reusable views.
- **Power BI Desktop** — data modelling, DAX measures and interactive reporting.
- **DAX** — filter-responsive KPIs and calculations.

## Workflow

1. Define the inventory accuracy business problem.
2. Inspect the dataset and perform data-quality checks.
3. Create the PostgreSQL database and import the audit CSV.
4. Analyse store, SKU, category and daily discrepancy patterns with SQL.
5. Separate shortages from surpluses and estimate their cost values.
6. Create four reusable PostgreSQL views.
7. Connect Power BI to PostgreSQL and build four report pages.
8. Interpret findings and document management actions and limitations.

## Key findings

The following findings were obtained from the PostgreSQL analysis of the synthetic dataset:

| KPI | Finding |
|---|---:|
| Total audit observations | 1,000 |
| Stores analysed | 10 |
| SKUs analysed | 100 |
| Audit period | 1–30 November 2026 |
| Matching observations | 672 |
| Discrepancy observations | 328 |
| Record-level inventory accuracy | 67.20% |
| Shortage observations | 190 |
| Surplus observations | 138 |
| Cumulative shortage units | 1,711 |
| Cumulative surplus units | 1,066 |
| Gross cumulative discrepancy units | 2,777 |

### Store-level observations

- **ST009** had the lowest record-level inventory accuracy at **61%**, with **39 discrepancy observations** and **217 cumulative shortage units**.
- **ST010** had the highest gross cumulative variance in the store summary (**329 units**) and is another candidate for investigation.
- ST009 recorded **95 cumulative surplus units** as well as its shortage units.

### Estimated financial discrepancy values

The final PostgreSQL validation query returned:

| Measure | Value |
|---|---:|
| Estimated shortage value | $105,708.00 |
| Estimated surplus value | $67,009.00 |
| Gross estimated discrepancy value | $172,717.00 |

The gross estimated discrepancy value equals the sum of the shortage and surplus estimates.

> **Interpretation caution:** Quantity and financial totals are cumulative across audit observations. If the same SKU is audited repeatedly, its variance may be counted more than once. These totals are not unique missing inventory, confirmed waste, cash loss or an accounting adjustment.

## Power BI report pages

1. **Executive Overview** — total audits, inventory accuracy, discrepancy observations, shortage units, store comparisons and daily accuracy trend.
2. **Store Performance** — store selection, KPIs, product-level discrepancies and category shortage/surplus comparisons.
3. **Product & Category Analysis** — SKU and category comparisons, discrepancy rates and high-discrepancy products.
4. **Financial Impact** — estimated shortage and surplus values by store, category and product.

## PostgreSQL views

The consolidated SQL file defines four reusable views:

| View | Purpose |
|---|---|
| `vw_store_inventory_summary` | Store-level audits, accuracy, discrepancy counts, shortage/surplus units and estimated values |
| `vw_product_inventory_summary` | SKU-level audit frequency, discrepancy rates, quantities and estimated values |
| `vw_category_financial_impact` | Category-level discrepancy frequency, shortage/surplus quantities and estimated values |
| `vw_daily_inventory_trend` | Daily audit totals, accuracy, discrepancy rates, quantities and estimated values |

## Data-quality checks

The preparation and validation work included:

- Power Query missing-value check: zero missing values reported.
- `audit_id` duplicate check: no duplicate audit IDs reported.
- Repeated `(audit_date, store_id, sku_id)` business-key check: no repeated combinations reported.
- Negative system and physical quantities: zero records reported.
- Non-positive unit cost: zero records reported.
- Column data types: reviewed and confirmed as appropriate.

A full-row duplicate comparison was not separately documented; the business-key duplicate check is not the same as comparing every field for exact duplicates.

## Management recommendations

1. **Prioritise ST009 for verification.** Its lower record-level accuracy and larger shortage observations make it a reasonable first store for a targeted recount.
2. **Review ST010's variance profile.** Its high gross cumulative variance warrants review of affected SKUs and audit history.
3. **Use SKU and category summaries to focus checks.** Prioritise products with repeated or large discrepancies, considering audit volume and unit cost.
4. **Reconcile stock movements.** Compare inventory records with sales, goods receipts, transfers, returns and stock adjustments.
5. **Record recounts separately.** Preserve original audit records and store subsequent recount results with their own date, reference and responsible person.
6. **Review operational controls.** Examine receiving verification, timely transaction posting, adjustment approvals and damage/write-off recording.

These are recommended investigation and control actions. The available dataset identifies discrepancy patterns but does not prove which operational process caused them.

## Root-cause investigation status and limitations

A separate `inventory_recount` table was created to record future recount observations linked to the original `audit_id`. It contained **zero recount records** at the time of review. No physical recount has been performed or verified in this dataset.

The dataset does not contain sales transactions, goods receipt notes, purchase orders, transfers, returns, expiry/damage records or stock-adjustment logs. Therefore, receiving errors, sales-posting delays, damage, expiry, adjustment errors and counting mistakes remain hypotheses—not confirmed root causes.

Other limitations:

- The dataset is synthetic and designed for demonstration.
- Only one month of audit data is available; monthly and year-on-year comparisons are not possible.
- Cumulative discrepancies can count repeated observations of the same SKU.
- The analysis does not establish unique physical loss or accounting loss.
- Root causes require linked transaction-level and recount evidence.

## Repository structure

```text
quick-commerce-inventory-intelligence/
├── README.md
├── Dataset/
│   ├── README.md
│   ├── inventory_audit_clean.csv
│   └── Quick_Commerce_Inventory_Audit_1000_Records.xlsx
├── SQL/
│   ├── README.md
│   └── queries_and_views.sql
├── PowerBI/
│   ├── README.md
│   ├── UPLOAD_FINAL_PBIX_HERE.md
│   └── Quick_Commerce_Inventory_Intelligence.pbix  # add your final PBIX
├── Documentation/
│   ├── README.md
│   └── Quick_Commerce_Inventory_Analysis_Report.docx
└── Screenshots/
    ├── README.md
    ├── Executive_Overview.png
    ├── Store_Performance.png
    ├── Product_Category_Analysis.png
    └── Financial_Impact.png
```

The data, report and screenshot files are included in the companion upload package. The final PBIX must be copied from your Power BI computer into `PowerBI/` before the repository is complete.

## How to reproduce

1. Create a PostgreSQL database named `quick_commerce_analytics`.
2. Run the table definition in `SQL/queries_and_views.sql` if the table does not already exist.
3. Import the synthetic CSV into `inventory_audit_clean` using pgAdmin (CSV, header enabled, comma delimiter). Do not import the same file twice.
4. Run the data-quality checks and analysis queries individually.
5. Run the four `CREATE OR REPLACE VIEW` statements.
6. Open the Power BI `.pbix` file, configure the PostgreSQL connection for your environment and refresh imported data if needed.
7. Use report slicers to explore store, category and audit-date selections.

## Conclusion

This project demonstrates an end-to-end analytics workflow: preparing data, storing it in PostgreSQL, investigating inventory discrepancies with SQL, creating reusable database views, developing DAX measures and presenting operational and estimated financial findings in Power BI.

The next analytical phase would connect audit observations to sales, receiving, transfer, return, damage and adjustment records so operational root causes can be tested rather than assumed.

---

**Project:** Quick Commerce Store Operations & Inventory Intelligence  
**Stack:** Excel / Power Query · PostgreSQL · SQL · Power BI · DAX  
**Dataset:** Synthetic, 1,000 observations, 10 stores, 100 SKUs, November 2026

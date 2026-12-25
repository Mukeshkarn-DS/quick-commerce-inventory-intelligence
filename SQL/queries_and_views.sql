/*
QUICK COMMERCE STORE OPERATIONS & INVENTORY INTELLIGENCE
Consolidated PostgreSQL file: schema, data-quality checks, analysis queries,
reusable views, and optional recount tracking.

Synthetic project dataset: 1,000 observations, 10 stores, 100 SKUs,
30 audit dates (1-30 November 2026).

WARNING: Estimated financial values are cumulative across audit observations,
not confirmed losses. A SKU may be audited more than once.

Run the table definition before importing the CSV if the table does not exist.
Import the CSV only once. Run analysis SELECT statements individually.
The CREATE OR REPLACE VIEW statements may be rerun safely.
*/

-- ============================================================================
-- 01. TABLE DEFINITION
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.inventory_audit_clean (
    audit_id TEXT PRIMARY KEY,
    audit_date DATE NOT NULL,
    store_id TEXT NOT NULL,
    sku_id TEXT NOT NULL,
    product_name TEXT NOT NULL,
    category TEXT NOT NULL,
    system_qty INTEGER NOT NULL CHECK (system_qty >= 0),
    physical_qty INTEGER NOT NULL CHECK (physical_qty >= 0),
    unit_cost NUMERIC(10,2) NOT NULL CHECK (unit_cost > 0)
);

-- ============================================================================
-- 02. DATASET OVERVIEW AND DATA QUALITY
-- ============================================================================

-- 02.1 Record count
SELECT COUNT(*) AS total_records
FROM public.inventory_audit_clean;

-- 02.2 Coverage
SELECT
    COUNT(DISTINCT store_id) AS total_stores,
    COUNT(DISTINCT sku_id) AS total_products,
    COUNT(DISTINCT audit_date) AS audit_days,
    MIN(audit_date) AS first_audit_date,
    MAX(audit_date) AS last_audit_date
FROM public.inventory_audit_clean;

-- 02.3 Missing required values
SELECT COUNT(*) FILTER (
    WHERE audit_id IS NULL OR audit_date IS NULL OR store_id IS NULL
       OR sku_id IS NULL OR product_name IS NULL OR category IS NULL
       OR system_qty IS NULL OR physical_qty IS NULL OR unit_cost IS NULL
) AS records_with_missing_required_values
FROM public.inventory_audit_clean;

-- 02.4 Invalid quantities and unit cost
SELECT
    COUNT(*) FILTER (WHERE system_qty < 0) AS negative_system_qty,
    COUNT(*) FILTER (WHERE physical_qty < 0) AS negative_physical_qty,
    COUNT(*) FILTER (WHERE unit_cost <= 0) AS invalid_unit_cost
FROM public.inventory_audit_clean;

-- 02.5 Duplicate audit IDs (normally prevented by primary key)
SELECT audit_id, COUNT(*) AS record_count
FROM public.inventory_audit_clean
GROUP BY audit_id
HAVING COUNT(*) > 1;

-- 02.6 Duplicate business observations
SELECT audit_date, store_id, sku_id, COUNT(*) AS record_count
FROM public.inventory_audit_clean
GROUP BY audit_date, store_id, sku_id
HAVING COUNT(*) > 1;

-- 02.7 Sample records
SELECT *
FROM public.inventory_audit_clean
ORDER BY audit_date, store_id, sku_id
LIMIT 10;

-- ============================================================================
-- 03. BUSINESS ANALYSIS QUERIES
-- ============================================================================

-- 03.1 Largest individual discrepancies
SELECT
    audit_date, store_id, sku_id, product_name, category,
    system_qty, physical_qty,
    physical_qty - system_qty AS variance_units,
    unit_cost,
    ABS(physical_qty - system_qty) * unit_cost AS estimated_discrepancy_value
FROM public.inventory_audit_clean
WHERE physical_qty <> system_qty
ORDER BY ABS(physical_qty - system_qty) DESC
LIMIT 20;

-- 03.2 Store-wise accuracy and discrepancy performance
SELECT
    store_id,
    COUNT(*) AS total_audited_records,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty <> physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS discrepancy_rate_pct,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty = physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS inventory_accuracy_pct,
    SUM(ABS(physical_qty - system_qty)) AS gross_variance_units
FROM public.inventory_audit_clean
GROUP BY store_id
ORDER BY discrepancy_rate_pct DESC, gross_variance_units DESC;

-- 03.3 Product/SKU-wise discrepancy frequency
SELECT
    sku_id, product_name, category,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty <> physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS discrepancy_rate_pct,
    SUM(ABS(physical_qty - system_qty)) AS gross_variance_units,
    COUNT(DISTINCT store_id) AS stores_audited
FROM public.inventory_audit_clean
GROUP BY sku_id, product_name, category
ORDER BY discrepancy_rate_pct DESC, gross_variance_units DESC
LIMIT 15;

-- 03.4 Top products by estimated discrepancy value
SELECT
    sku_id, product_name, category,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    COALESCE(
        SUM(ABS(physical_qty - system_qty)) FILTER (
            WHERE system_qty <> physical_qty
        ), 0
    ) AS gross_variance_units,
    ROUND(
        COALESCE(
            SUM(ABS(physical_qty - system_qty) * unit_cost) FILTER (
                WHERE system_qty <> physical_qty
            ), 0
        ), 2
    ) AS estimated_discrepancy_value
FROM public.inventory_audit_clean
GROUP BY sku_id, product_name, category
HAVING COUNT(*) FILTER (WHERE system_qty <> physical_qty) > 0
ORDER BY estimated_discrepancy_value DESC
LIMIT 15;

-- 03.5 Store x category analysis
SELECT
    store_id, category,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty <> physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS discrepancy_rate_pct,
    COALESCE(
        SUM(ABS(physical_qty - system_qty)) FILTER (
            WHERE system_qty <> physical_qty
        ), 0
    ) AS gross_variance_units,
    ROUND(
        COALESCE(
            SUM(ABS(physical_qty - system_qty) * unit_cost) FILTER (
                WHERE system_qty <> physical_qty
            ), 0
        ), 2
    ) AS estimated_discrepancy_value
FROM public.inventory_audit_clean
GROUP BY store_id, category
ORDER BY estimated_discrepancy_value DESC;

-- 03.6 Daily discrepancy and accuracy trend
SELECT
    audit_date,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty <> physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS discrepancy_rate_pct,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty = physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS inventory_accuracy_pct,
    SUM(ABS(physical_qty - system_qty)) AS gross_variance_units
FROM public.inventory_audit_clean
GROUP BY audit_date
ORDER BY audit_date ASC;

-- 03.7 Shortage vs surplus by store
-- Shortage: physical_qty < system_qty. Surplus: physical_qty > system_qty.
SELECT
    store_id,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE physical_qty < system_qty) AS shortage_records,
    COUNT(*) FILTER (WHERE physical_qty > system_qty) AS surplus_records,
    COALESCE(
        SUM(system_qty - physical_qty) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,
    COALESCE(
        SUM(physical_qty - system_qty) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units
FROM public.inventory_audit_clean
GROUP BY store_id
ORDER BY shortage_units DESC, surplus_units DESC;

-- 03.8 Category-wise shortage/surplus financial impact
SELECT
    category,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE physical_qty < system_qty) AS shortage_records,
    COUNT(*) FILTER (WHERE physical_qty > system_qty) AS surplus_records,
    COALESCE(
        SUM((system_qty - physical_qty) * unit_cost) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS estimated_shortage_value,
    COALESCE(
        SUM((physical_qty - system_qty) * unit_cost) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS estimated_surplus_value,
    COALESCE(
        SUM(ABS(physical_qty - system_qty) * unit_cost) FILTER (
            WHERE physical_qty <> system_qty
        ), 0
    ) AS gross_estimated_discrepancy_value
FROM public.inventory_audit_clean
GROUP BY category
ORDER BY estimated_shortage_value DESC;

-- 03.9 Store-wise estimated shortage/surplus financial impact
SELECT
    store_id,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE physical_qty < system_qty) AS shortage_records,
    COALESCE(
        SUM(system_qty - physical_qty) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,
    COALESCE(
        SUM((system_qty - physical_qty) * unit_cost) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS estimated_shortage_value,
    COALESCE(
        SUM((physical_qty - system_qty) * unit_cost) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS estimated_surplus_value,
    COALESCE(
        SUM(ABS(physical_qty - system_qty) * unit_cost) FILTER (
            WHERE physical_qty <> system_qty
        ), 0
    ) AS gross_estimated_discrepancy_value
FROM public.inventory_audit_clean
GROUP BY store_id
ORDER BY estimated_shortage_value DESC;

-- 03.10 Overall KPI and financial reconciliation
SELECT
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE physical_qty <> system_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE physical_qty = system_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS inventory_accuracy_pct,
    COUNT(*) FILTER (WHERE physical_qty < system_qty) AS shortage_records,
    COUNT(*) FILTER (WHERE physical_qty > system_qty) AS surplus_records,
    COALESCE(
        SUM(system_qty - physical_qty) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,
    COALESCE(
        SUM(physical_qty - system_qty) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units,
    SUM(ABS(physical_qty - system_qty)) AS gross_discrepancy_units,
    ROUND(
        COALESCE(
            SUM((system_qty - physical_qty) * unit_cost) FILTER (
                WHERE physical_qty < system_qty
            ), 0
        ), 2
    ) AS estimated_shortage_value,
    ROUND(
        COALESCE(
            SUM((physical_qty - system_qty) * unit_cost) FILTER (
                WHERE physical_qty > system_qty
            ), 0
        ), 2
    ) AS estimated_surplus_value,
    ROUND(
        COALESCE(
            SUM(ABS(physical_qty - system_qty) * unit_cost) FILTER (
                WHERE physical_qty <> system_qty
            ), 0
        ), 2
    ) AS gross_estimated_discrepancy_value
FROM public.inventory_audit_clean;

-- ============================================================================
-- 04. REUSABLE POSTGRESQL VIEWS
-- ============================================================================

-- 04.1 Store inventory summary
CREATE OR REPLACE VIEW public.vw_store_inventory_summary AS
SELECT
    store_id,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty = physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS inventory_accuracy_pct,
    COUNT(*) FILTER (WHERE physical_qty < system_qty) AS shortage_records,
    COUNT(*) FILTER (WHERE physical_qty > system_qty) AS surplus_records,
    COALESCE(
        SUM(system_qty - physical_qty) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,
    COALESCE(
        SUM(physical_qty - system_qty) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units,
    COALESCE(
        SUM((system_qty - physical_qty) * unit_cost) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS estimated_shortage_value,
    COALESCE(
        SUM((physical_qty - system_qty) * unit_cost) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS estimated_surplus_value,
    COALESCE(
        SUM(ABS(physical_qty - system_qty) * unit_cost) FILTER (
            WHERE physical_qty <> system_qty
        ), 0
    ) AS gross_estimated_discrepancy_value
FROM public.inventory_audit_clean
GROUP BY store_id;

-- 04.2 Product inventory summary
CREATE OR REPLACE VIEW public.vw_product_inventory_summary AS
SELECT
    sku_id, product_name, category,
    COUNT(*) AS total_audits,
    COUNT(DISTINCT store_id) AS stores_audited,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty <> physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS discrepancy_rate_pct,
    COUNT(*) FILTER (WHERE physical_qty < system_qty) AS shortage_records,
    COUNT(*) FILTER (WHERE physical_qty > system_qty) AS surplus_records,
    COALESCE(
        SUM(system_qty - physical_qty) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,
    COALESCE(
        SUM(physical_qty - system_qty) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units,
    COALESCE(
        SUM(ABS(physical_qty - system_qty)) FILTER (
            WHERE system_qty <> physical_qty
        ), 0
    ) AS gross_variance_units,
    COALESCE(
        SUM((system_qty - physical_qty) * unit_cost) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS estimated_shortage_value,
    COALESCE(
        SUM((physical_qty - system_qty) * unit_cost) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS estimated_surplus_value,
    COALESCE(
        SUM(ABS(physical_qty - system_qty) * unit_cost) FILTER (
            WHERE system_qty <> physical_qty
        ), 0
    ) AS estimated_discrepancy_value
FROM public.inventory_audit_clean
GROUP BY sku_id, product_name, category;

-- 04.3 Category financial impact
CREATE OR REPLACE VIEW public.vw_category_financial_impact AS
SELECT
    category,
    COUNT(*) AS total_audits,
    COUNT(DISTINCT store_id) AS stores_audited,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty <> physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS discrepancy_rate_pct,
    COUNT(*) FILTER (WHERE physical_qty < system_qty) AS shortage_records,
    COUNT(*) FILTER (WHERE physical_qty > system_qty) AS surplus_records,
    COALESCE(
        SUM(system_qty - physical_qty) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,
    COALESCE(
        SUM(physical_qty - system_qty) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units,
    ROUND(
        COALESCE(
            SUM((system_qty - physical_qty) * unit_cost) FILTER (
                WHERE physical_qty < system_qty
            ), 0
        ), 2
    ) AS estimated_shortage_value,
    ROUND(
        COALESCE(
            SUM((physical_qty - system_qty) * unit_cost) FILTER (
                WHERE physical_qty > system_qty
            ), 0
        ), 2
    ) AS estimated_surplus_value,
    ROUND(
        COALESCE(
            SUM(ABS(physical_qty - system_qty) * unit_cost) FILTER (
                WHERE system_qty <> physical_qty
            ), 0
        ), 2
    ) AS gross_discrepancy_value
FROM public.inventory_audit_clean
GROUP BY category;

-- 04.4 Daily inventory trend
CREATE OR REPLACE VIEW public.vw_daily_inventory_trend AS
SELECT
    audit_date,
    COUNT(*) AS total_audits,
    COUNT(*) FILTER (WHERE system_qty <> physical_qty) AS discrepancy_records,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty <> physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS discrepancy_rate_pct,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE system_qty = physical_qty)
        / NULLIF(COUNT(*), 0), 2
    ) AS inventory_accuracy_pct,
    COUNT(*) FILTER (WHERE physical_qty < system_qty) AS shortage_records,
    COUNT(*) FILTER (WHERE physical_qty > system_qty) AS surplus_records,
    COALESCE(
        SUM(system_qty - physical_qty) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,
    COALESCE(
        SUM(physical_qty - system_qty) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units,
    SUM(ABS(physical_qty - system_qty)) AS gross_variance_units,
    ROUND(
        COALESCE(
            SUM((system_qty - physical_qty) * unit_cost) FILTER (
                WHERE physical_qty < system_qty
            ), 0
        ), 2
    ) AS estimated_shortage_value,
    ROUND(
        COALESCE(
            SUM((physical_qty - system_qty) * unit_cost) FILTER (
                WHERE physical_qty > system_qty
            ), 0
        ), 2
    ) AS estimated_surplus_value
FROM public.inventory_audit_clean
GROUP BY audit_date;

-- ============================================================================
-- 05. OPTIONAL PHYSICAL RECOUNT TRACKING
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.inventory_recount (
    recount_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    original_audit_id TEXT NOT NULL
        REFERENCES public.inventory_audit_clean(audit_id),
    recount_date DATE NOT NULL,
    recount_qty INTEGER NOT NULL CHECK (recount_qty >= 0),
    recounted_by TEXT,
    recount_notes TEXT
);

-- Empty until actual recount records are entered.
SELECT COUNT(*) AS total_recount_records
FROM public.inventory_recount;

-- Compare recount observations with their original audit observations.
SELECT
    a.store_id,
    a.sku_id,
    a.product_name,
    a.system_qty,
    a.physical_qty AS original_physical_qty,
    r.recount_date,
    r.recount_qty,
    r.recount_qty - a.system_qty AS verified_variance,
    r.recount_qty - a.physical_qty AS change_from_original_count,
    CASE
        WHEN r.recount_qty = a.system_qty
            THEN 'No discrepancy observed on recount'
        ELSE 'Discrepancy remains on recount'
    END AS recount_status
FROM public.inventory_recount AS r
JOIN public.inventory_audit_clean AS a
    ON r.original_audit_id = a.audit_id
ORDER BY r.recount_date DESC, a.store_id, a.sku_id;

-- ============================================================================
-- 06. VIEW VERIFICATION
-- ============================================================================

SELECT schemaname, viewname
FROM pg_catalog.pg_views
WHERE schemaname = 'public'
  AND viewname IN (
      'vw_store_inventory_summary',
      'vw_product_inventory_summary',
      'vw_category_financial_impact',
      'vw_daily_inventory_trend'
  )
ORDER BY viewname;

SELECT COUNT(*) AS store_view_rows
FROM public.vw_store_inventory_summary;

SELECT COUNT(*) AS product_view_rows
FROM public.vw_product_inventory_summary;

SELECT COUNT(*) AS category_view_rows
FROM public.vw_category_financial_impact;

SELECT COUNT(*) AS daily_view_rows
FROM public.vw_daily_inventory_trend;

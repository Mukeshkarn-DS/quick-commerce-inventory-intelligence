CREATE TABLE inventory_audit_clean (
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

SELECT COUNT(*) AS total_records
FROM inventory_audit_clean;

SELECT *
FROM inventory_audit_clean
LIMIT 10;

SELECT
    COUNT(DISTINCT store_id) AS total_stores,
    COUNT(DISTINCT sku_id) AS total_products,
    COUNT(DISTINCT audit_date) AS audit_days
FROM inventory_audit_clean;


SELECT
    audit_date,
    store_id,
    sku_id,
    product_name,
    system_qty,
    physical_qty,

    (physical_qty - system_qty)
        AS variance_units

FROM inventory_audit_clean

WHERE physical_qty <> system_qty

ORDER BY ABS(physical_qty - system_qty) DESC

LIMIT 20;



SELECT
    store_id,

    COUNT(*) AS total_audited_records,

    COUNT(*) FILTER (
        WHERE system_qty <> physical_qty
    ) AS discrepancy_records,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty <> physical_qty
        ) / COUNT(*), 2
    ) AS discrepancy_rate_pct,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty = physical_qty
        ) / COUNT(*), 2
    ) AS inventory_accuracy_pct,

    SUM(ABS(physical_qty - system_qty))
        AS gross_variance_units

FROM inventory_audit_clean

GROUP BY store_id

ORDER BY discrepancy_rate_pct DESC;




SELECT
    sku_id,
    product_name,

    COUNT(*) AS total_audits,

    COUNT(*) FILTER (
        WHERE system_qty <> physical_qty
    ) AS discrepancy_records,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty <> physical_qty
        ) / COUNT(*), 2
    ) AS discrepancy_rate_pct,

    SUM(
        ABS(physical_qty - system_qty)
    ) AS gross_variance_units,

    COUNT(DISTINCT store_id) AS stores_audited

FROM inventory_audit_clean

GROUP BY
    sku_id,
    product_name

ORDER BY
    discrepancy_rate_pct DESC,
    gross_variance_units DESC

LIMIT 15;

SELECT
    sku_id,
    product_name,

    COUNT(*) AS total_audits,

    COUNT(*) FILTER (
        WHERE system_qty <> physical_qty
    ) AS discrepancy_records,

    SUM(
        ABS(physical_qty - system_qty)
    ) FILTER (
        WHERE system_qty <> physical_qty
    ) AS gross_variance_units,

    ROUND(
        SUM(
            ABS(physical_qty - system_qty) * unit_cost
        ) FILTER (
            WHERE system_qty <> physical_qty
        ),
        2
    ) AS estimated_discrepancy_value

FROM inventory_audit_clean

GROUP BY
    sku_id,
    product_name

HAVING COUNT(*) FILTER (
    WHERE system_qty <> physical_qty
) > 0

ORDER BY estimated_discrepancy_value DESC

LIMIT 15;

SELECT
    store_id,
    category,

    COUNT(*) AS total_audits,

    COUNT(*) FILTER (
        WHERE system_qty <> physical_qty
    ) AS discrepancy_records,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty <> physical_qty
        ) / COUNT(*),
        2
    ) AS discrepancy_rate_pct,

    COALESCE(
        SUM(ABS(physical_qty - system_qty))
        FILTER (
            WHERE system_qty <> physical_qty
        ), 0
    ) AS gross_variance_units,

    ROUND(
        COALESCE(
            SUM(
                ABS(physical_qty - system_qty) * unit_cost
            ) FILTER (
                WHERE system_qty <> physical_qty
            ), 0
        ), 2
    ) AS estimated_discrepancy_value

FROM inventory_audit_clean

GROUP BY
    store_id,
    category

ORDER BY
    estimated_discrepancy_value DESC;

select * from inventory_audit_clean ;

SELECT
    audit_date,
    store_id,
    sku_id,
    COUNT(*) AS duplicate_count

FROM inventory_audit_clean

GROUP BY
    audit_date,
    store_id,
    sku_id

HAVING COUNT(*) > 1;

"data-quality check "


SELECT
    COUNT(*) AS total_records,

    COUNT(*) FILTER (
        WHERE audit_id IS NULL
        OR audit_date IS NULL
        OR store_id IS NULL
        OR sku_id IS NULL
        OR system_qty IS NULL
        OR physical_qty IS NULL
        OR unit_cost IS NULL
    ) AS missing_records,

    COUNT(*) FILTER (
        WHERE system_qty < 0
    ) AS negative_system_qty,

    COUNT(*) FILTER (
        WHERE physical_qty < 0
    ) AS negative_physical_qty,

    COUNT(*) FILTER (
        WHERE unit_cost <= 0
    ) AS invalid_unit_cost

FROM inventory_audit_clean;

#Daily trend

SELECT
    audit_date,

    COUNT(*) AS total_audits,

    COUNT(*) FILTER (
        WHERE physical_qty <> system_qty
    ) AS discrepancy_records,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE physical_qty <> system_qty
        ) / COUNT(*),
        2
    ) AS discrepancy_rate_pct,

    SUM(
        ABS(physical_qty - system_qty)
    ) AS gross_variance_units

FROM inventory_audit_clean

GROUP BY audit_date

ORDER BY audit_date ASC;


""view table""

CREATE OR REPLACE VIEW vw_store_inventory_summary AS

SELECT
    store_id,

    COUNT(*) AS total_audits,

    COUNT(*) FILTER (
        WHERE system_qty <> physical_qty
    ) AS discrepancy_records,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty = physical_qty
        ) / COUNT(*), 2
    ) AS inventory_accuracy_pct,

    COUNT(*) FILTER (
        WHERE physical_qty < system_qty
    ) AS shortage_records,

    COUNT(*) FILTER (
        WHERE physical_qty > system_qty
    ) AS surplus_records,

    COALESCE(
        SUM(system_qty - physical_qty)
        FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,

    COALESCE(
        SUM(physical_qty - system_qty)
        FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units,

    COALESCE(
        SUM(
            (system_qty - physical_qty) * unit_cost
        ) FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS estimated_shortage_value,

    COALESCE(
        SUM(
            (physical_qty - system_qty) * unit_cost
        ) FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS estimated_surplus_value

FROM inventory_audit_clean

GROUP BY store_id;

SELECT *
FROM vw_store_inventory_summary
ORDER BY estimated_shortage_value DESC;

SELECT *
FROM vw_store_inventory_summary;

"Product Inventory Summary"

CREATE OR REPLACE VIEW vw_product_inventory_summary AS

SELECT
    sku_id,
    product_name,
    category,

    COUNT(*) AS total_audits,

    COUNT(DISTINCT store_id) AS stores_audited,

    COUNT(*) FILTER (
        WHERE system_qty <> physical_qty
    ) AS discrepancy_records,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty <> physical_qty
        ) / COUNT(*), 2
    ) AS discrepancy_rate_pct,

    COUNT(*) FILTER (
        WHERE physical_qty < system_qty
    ) AS shortage_records,

    COUNT(*) FILTER (
        WHERE physical_qty > system_qty
    ) AS surplus_records,

    COALESCE(
        SUM(system_qty - physical_qty)
        FILTER (WHERE physical_qty < system_qty), 0
    ) AS shortage_units,

    COALESCE(
        SUM(physical_qty - system_qty)
        FILTER (WHERE physical_qty > system_qty), 0
    ) AS surplus_units,

    COALESCE(
        SUM(ABS(physical_qty - system_qty))
        FILTER (WHERE system_qty <> physical_qty), 0
    ) AS gross_variance_units,

    COALESCE(
        SUM((system_qty - physical_qty) * unit_cost)
        FILTER (WHERE physical_qty < system_qty), 0
    ) AS estimated_shortage_value,

    COALESCE(
        SUM((physical_qty - system_qty) * unit_cost)
        FILTER (WHERE physical_qty > system_qty), 0
    ) AS estimated_surplus_value,

    COALESCE(
        SUM(ABS(physical_qty - system_qty) * unit_cost)
        FILTER (WHERE system_qty <> physical_qty), 0
    ) AS estimated_discrepancy_value

FROM inventory_audit_clean

GROUP BY
    sku_id,
    product_name,
    category;

	
SELECT *
FROM vw_product_inventory_summary
ORDER BY estimated_discrepancy_value DESC;


	"Category Financial Impact"

	CREATE OR REPLACE VIEW vw_category_financial_impact AS

SELECT
    category,

    COUNT(*) AS total_audits,

    COUNT(DISTINCT store_id) AS stores_audited,

    COUNT(*) FILTER (
        WHERE system_qty <> physical_qty
    ) AS discrepancy_records,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty <> physical_qty
        ) / COUNT(*), 2
    ) AS discrepancy_rate_pct,

    COUNT(*) FILTER (
        WHERE physical_qty < system_qty
    ) AS shortage_records,

    COUNT(*) FILTER (
        WHERE physical_qty > system_qty
    ) AS surplus_records,

    COALESCE(
        SUM(system_qty - physical_qty)
        FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,

    COALESCE(
        SUM(physical_qty - system_qty)
        FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units,

    ROUND(
        COALESCE(
            SUM(
                (system_qty - physical_qty) * unit_cost
            ) FILTER (
                WHERE physical_qty < system_qty
            ), 0
        ), 2
    ) AS estimated_shortage_value,

    ROUND(
        COALESCE(
            SUM(
                (physical_qty - system_qty) * unit_cost
            ) FILTER (
                WHERE physical_qty > system_qty
            ), 0
        ), 2
    ) AS estimated_surplus_value,

    ROUND(
        COALESCE(
            SUM(
                ABS(physical_qty - system_qty) * unit_cost
            ) FILTER (
                WHERE system_qty <> physical_qty
            ), 0
        ), 2
    ) AS gross_discrepancy_value

FROM inventory_audit_clean

GROUP BY category;


SELECT *
FROM vw_category_financial_impact
ORDER BY estimated_shortage_value DESC;

"Daily Inventory Trend"

CREATE OR REPLACE VIEW vw_daily_inventory_trend AS

SELECT
    audit_date,

    COUNT(*) AS total_audits,

    COUNT(*) FILTER (
        WHERE system_qty <> physical_qty
    ) AS discrepancy_records,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty <> physical_qty
        ) / COUNT(*), 2
    ) AS discrepancy_rate_pct,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE system_qty = physical_qty
        ) / COUNT(*), 2
    ) AS inventory_accuracy_pct,

    COUNT(*) FILTER (
        WHERE physical_qty < system_qty
    ) AS shortage_records,

    COUNT(*) FILTER (
        WHERE physical_qty > system_qty
    ) AS surplus_records,

    COALESCE(
        SUM(system_qty - physical_qty)
        FILTER (
            WHERE physical_qty < system_qty
        ), 0
    ) AS shortage_units,

    COALESCE(
        SUM(physical_qty - system_qty)
        FILTER (
            WHERE physical_qty > system_qty
        ), 0
    ) AS surplus_units,

    SUM(ABS(physical_qty - system_qty))
        AS gross_variance_units,

    ROUND(
        COALESCE(
            SUM(
                (system_qty - physical_qty) * unit_cost
            ) FILTER (
                WHERE physical_qty < system_qty
            ), 0
        ), 2
    ) AS estimated_shortage_value,

    ROUND(
        COALESCE(
            SUM(
                (physical_qty - system_qty) * unit_cost
            ) FILTER (
                WHERE physical_qty > system_qty
            ), 0
        ), 2
    ) AS estimated_surplus_value

FROM inventory_audit_clean

GROUP BY audit_date;


SELECT *
FROM vw_daily_inventory_trend
ORDER BY audit_date ASC;

SELECT
    COUNT(*) AS daily_rows,
    SUM(total_audits) AS total_audits
FROM vw_daily_inventory_trend;

SELECT
    schemaname,
    viewname
FROM pg_catalog.pg_views
WHERE schemaname = 'public'
AND viewname IN (
    'vw_store_inventory_summary',
    'vw_product_inventory_summary',
    'vw_category_financial_impact',
    'vw_daily_inventory_trend'
)
ORDER BY viewname;


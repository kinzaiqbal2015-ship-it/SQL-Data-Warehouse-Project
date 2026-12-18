/*
=========================================================
SILVER LAYER - DATA QUALITY CHECKS
=========================================================
Purpose:
Validate data quality after loading the Silver Layer.
=========================================================
*/

-- 1. ROW COUNT CHECKS
PRINT '====================================';
PRINT '1. ROW COUNT CHECKS';
PRINT '====================================';

SELECT 'crm_cust_info' AS table_name, COUNT(*) AS total_records FROM silver.crm_cust_info
UNION ALL
SELECT 'crm_prd_info', COUNT(*) FROM silver.crm_prd_info
UNION ALL
SELECT 'crm_sales_details', COUNT(*) FROM silver.crm_sales_details
UNION ALL
SELECT 'erp_loc_a101', COUNT(*) FROM silver.erp_loc_a101
UNION ALL
SELECT 'erp_cust_az12', COUNT(*) FROM silver.erp_cust_az12
UNION ALL
SELECT 'erp_px_cat_g1v2', COUNT(*) FROM silver.erp_px_cat_g1v2;


-- 2. NULL VALUE CHECKS
PRINT '====================================';
PRINT '2. NULL VALUE CHECKS';
PRINT '====================================';

-- CRM CUSTOMER INFO
SELECT *
FROM silver.crm_cust_info
WHERE cst_id IS NULL
   OR cst_key IS NULL
   OR cst_firstname IS NULL
   OR cst_lastname IS NULL;

-- CRM PRODUCT INFO
SELECT *
FROM silver.crm_prd_info
WHERE prd_id IS NULL
   OR prd_key IS NULL
   OR prd_nm IS NULL;

-- CRM SALES DETAILS
SELECT *
FROM silver.crm_sales_details
WHERE sls_ord_num IS NULL
   OR sls_prd_key IS NULL
   OR sls_cust_id IS NULL;

-- ERP LOCATION
SELECT *
FROM silver.erp_loc_a101
WHERE cid IS NULL;

-- ERP CUSTOMER
SELECT *
FROM silver.erp_cust_az12
WHERE cid IS NULL;

-- ERP PRODUCT CATEGORY
SELECT *
FROM silver.erp_px_cat_g1v2
WHERE id IS NULL;


-- 3. DUPLICATE CHECKS
PRINT '====================================';
PRINT '3. DUPLICATE CHECKS';
PRINT '====================================';

-- DUPLICATE CUSTOMER IDs
SELECT cst_id, COUNT(*) AS duplicate_count
FROM silver.crm_cust_info
GROUP BY cst_id
HAVING COUNT(*) > 1;

-- DUPLICATE PRODUCT IDs
SELECT prd_id, COUNT(*) AS duplicate_count
FROM silver.crm_prd_info
GROUP BY prd_id
HAVING COUNT(*) > 1;

-- DUPLICATE SALES RECORDS
SELECT sls_ord_num, sls_prd_key, COUNT(*) AS duplicate_count
FROM silver.crm_sales_details
GROUP BY sls_ord_num, sls_prd_key
HAVING COUNT(*) > 1;

-- DUPLICATE ERP CUSTOMER IDs
SELECT cid, COUNT(*) AS duplicate_count
FROM silver.erp_cust_az12
GROUP BY cid
HAVING COUNT(*) > 1;

-- DUPLICATE ERP LOCATION IDs
SELECT cid, COUNT(*) AS duplicate_count
FROM silver.erp_loc_a101
GROUP BY cid
HAVING COUNT(*) > 1;

-- DUPLICATE CATEGORY IDs
SELECT id, COUNT(*) AS duplicate_count
FROM silver.erp_px_cat_g1v2
GROUP BY id
HAVING COUNT(*) > 1;


-- 4. STANDARDIZATION CHECKS
PRINT '====================================';
PRINT '4. STANDARDIZATION CHECKS';
PRINT '====================================';

-- CUSTOMER MARITAL STATUS
SELECT DISTINCT cst_marital_status
FROM silver.crm_cust_info;

-- CUSTOMER GENDER
SELECT DISTINCT cst_gndr
FROM silver.crm_cust_info;

-- PRODUCT LINE
SELECT DISTINCT prd_line
FROM silver.crm_prd_info;

-- ERP CUSTOMER GENDER
SELECT DISTINCT gen
FROM silver.erp_cust_az12;

-- COUNTRY STANDARDIZATION
SELECT DISTINCT cntry
FROM silver.erp_loc_a101;


-- 5. DATE VALIDATION CHECKS
PRINT '====================================';
PRINT '5. DATE VALIDATION CHECKS';
PRINT '====================================';

-- CUSTOMER CREATION DATE
SELECT *
FROM silver.crm_cust_info
WHERE cst_create_date > GETDATE();

-- PRODUCT START DATE AND END DATE
SELECT *
FROM silver.crm_prd_info
WHERE prd_start_dt IS NOT NULL
  AND prd_end_dt IS NOT NULL
  AND prd_start_dt > prd_end_dt;

-- SALES ORDER DATE VALIDATION
SELECT *
FROM silver.crm_sales_details
WHERE sls_order_dt > GETDATE()
   OR sls_ship_dt < sls_order_dt
   OR sls_due_dt < sls_order_dt;

-- FUTURE CUSTOMER BIRTH DATES
SELECT *
FROM silver.erp_cust_az12
WHERE bdate > GETDATE();


-- 6. REFERENTIAL INTEGRITY CHECKS
PRINT '====================================';
PRINT '6. REFERENTIAL INTEGRITY CHECKS';
PRINT '====================================';

-- SALES WITHOUT MATCHING CUSTOMER
SELECT s.*
FROM silver.crm_sales_details s
LEFT JOIN silver.crm_cust_info c
    ON s.sls_cust_id = c.cst_id
WHERE c.cst_id IS NULL;

-- SALES WITHOUT MATCHING PRODUCT
SELECT s.*
FROM silver.crm_sales_details s
LEFT JOIN silver.crm_prd_info p
    ON s.sls_prd_key = p.prd_key
WHERE p.prd_key IS NULL;

-- PRODUCTS WITHOUT MATCHING CATEGORY
SELECT p.*
FROM silver.crm_prd_info p
LEFT JOIN silver.erp_px_cat_g1v2 e
    ON p.cat_id = e.id
WHERE e.id IS NULL;

-- ERP CUSTOMERS WITHOUT MATCHING CRM CUSTOMERS
SELECT e.*
FROM silver.erp_cust_az12 e
LEFT JOIN silver.crm_cust_info c
    ON e.cid = c.cst_key
WHERE c.cst_key IS NULL;

-- ERP LOCATIONS WITHOUT MATCHING CRM CUSTOMERS
SELECT e.*
FROM silver.erp_loc_a101 e
LEFT JOIN silver.crm_cust_info c
    ON e.cid = c.cst_key
WHERE c.cst_key IS NULL;


-- 7. BUSINESS RULE VALIDATION
PRINT '====================================';
PRINT '7. BUSINESS RULE VALIDATION';
PRINT '====================================';

-- NEGATIVE PRODUCT COSTS
SELECT *
FROM silver.crm_prd_info
WHERE prd_cost < 0;

-- INVALID SALES VALUES
SELECT *
FROM silver.crm_sales_details
WHERE sls_sales < 0
   OR sls_quantity <= 0
   OR sls_price < 0;

-- SALES AMOUNT CONSISTENCY
SELECT *
FROM silver.crm_sales_details
WHERE sls_sales <> sls_quantity * ABS(sls_price);

-- INVALID PRODUCT DATE RANGES
SELECT *
FROM silver.crm_prd_info
WHERE prd_start_dt IS NULL;


-- 8. DATA WAREHOUSE AUDIT CHECKS
PRINT '====================================';
PRINT '8. DATA WAREHOUSE AUDIT CHECKS';
PRINT '====================================';

SELECT 'crm_cust_info' AS table_name, COUNT(*) AS missing_audit_dates
FROM silver.crm_cust_info
WHERE dwh_create_date IS NULL

UNION ALL

SELECT 'crm_prd_info', COUNT(*)
FROM silver.crm_prd_info
WHERE dwh_create_date IS NULL

UNION ALL

SELECT 'crm_sales_details', COUNT(*)
FROM silver.crm_sales_details
WHERE dwh_create_date IS NULL

UNION ALL

SELECT 'erp_loc_a101', COUNT(*)
FROM silver.erp_loc_a101
WHERE dwh_create_date IS NULL

UNION ALL

SELECT 'erp_cust_az12', COUNT(*)
FROM silver.erp_cust_az12
WHERE dwh_create_date IS NULL

UNION ALL

SELECT 'erp_px_cat_g1v2', COUNT(*)
FROM silver.erp_px_cat_g1v2
WHERE dwh_create_date IS NULL;


PRINT '====================================';
PRINT 'SILVER LAYER QUALITY CHECKS COMPLETED';
PRINT '====================================';

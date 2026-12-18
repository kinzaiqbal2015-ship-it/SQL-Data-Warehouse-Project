/*
=========================================================
BRONZE LAYER - DATA QUALITY CHECKS
=========================================================
Purpose:
Validate raw data loaded into the Bronze Layer.
These checks identify missing values, duplicates,
invalid values, and unexpected source-data patterns.

Note:
Bronze is the raw layer. Values are inspected rather than
cleaned or standardized in this script.
=========================================================
*/

-- 1. ROW COUNT CHECKS
PRINT '====================================';
PRINT '1. ROW COUNT CHECKS';
PRINT '====================================';

SELECT 'crm_cust_info' AS table_name, COUNT(*) AS total_records
FROM bronze.crm_cust_info
UNION ALL
SELECT 'crm_prd_info', COUNT(*) FROM bronze.crm_prd_info
UNION ALL
SELECT 'crm_sales_details', COUNT(*) FROM bronze.crm_sales_details
UNION ALL
SELECT 'erp_loc_a101', COUNT(*) FROM bronze.erp_loc_a101
UNION ALL
SELECT 'erp_cust_az12', COUNT(*) FROM bronze.erp_cust_az12
UNION ALL
SELECT 'erp_px_cat_g1v2', COUNT(*) FROM bronze.erp_px_cat_g1v2;


-- 2. NULL VALUE CHECKS
PRINT '====================================';
PRINT '2. NULL VALUE CHECKS';
PRINT '====================================';

-- CRM CUSTOMER INFO
SELECT *
FROM bronze.crm_cust_info
WHERE cst_id IS NULL
   OR cst_key IS NULL
   OR cst_firstname IS NULL
   OR cst_lastname IS NULL;

-- CRM PRODUCT INFO
SELECT *
FROM bronze.crm_prd_info
WHERE prd_id IS NULL
   OR prd_key IS NULL
   OR prd_nm IS NULL;

-- CRM SALES DETAILS
SELECT *
FROM bronze.crm_sales_details
WHERE sls_ord_num IS NULL
   OR sls_prd_key IS NULL
   OR sls_cust_id IS NULL;

-- ERP LOCATION
SELECT *
FROM bronze.erp_loc_a101
WHERE cid IS NULL;

-- ERP CUSTOMER
SELECT *
FROM bronze.erp_cust_az12
WHERE cid IS NULL;

-- ERP PRODUCT CATEGORY
SELECT *
FROM bronze.erp_px_cat_g1v2
WHERE id IS NULL;


-- 3. DUPLICATE CHECKS
PRINT '====================================';
PRINT '3. DUPLICATE CHECKS';
PRINT '====================================';

-- DUPLICATE CRM CUSTOMER IDs
SELECT cst_id, COUNT(*) AS duplicate_count
FROM bronze.crm_cust_info
GROUP BY cst_id
HAVING COUNT(*) > 1;

-- DUPLICATE CRM PRODUCT IDs
SELECT prd_id, COUNT(*) AS duplicate_count
FROM bronze.crm_prd_info
GROUP BY prd_id
HAVING COUNT(*) > 1;

-- DUPLICATE SALES ORDER AND PRODUCT COMBINATIONS
SELECT sls_ord_num, sls_prd_key, COUNT(*) AS duplicate_count
FROM bronze.crm_sales_details
GROUP BY sls_ord_num, sls_prd_key
HAVING COUNT(*) > 1;

-- DUPLICATE ERP CUSTOMER IDs
SELECT cid, COUNT(*) AS duplicate_count
FROM bronze.erp_cust_az12
GROUP BY cid
HAVING COUNT(*) > 1;

-- DUPLICATE ERP LOCATION IDs
SELECT cid, COUNT(*) AS duplicate_count
FROM bronze.erp_loc_a101
GROUP BY cid
HAVING COUNT(*) > 1;

-- DUPLICATE ERP PRODUCT CATEGORY IDs
SELECT id, COUNT(*) AS duplicate_count
FROM bronze.erp_px_cat_g1v2
GROUP BY id
HAVING COUNT(*) > 1;


-- 4. STANDARDIZATION / DISTINCT VALUE INSPECTION
PRINT '====================================';
PRINT '4. DISTINCT VALUE INSPECTION';
PRINT '====================================';

-- CUSTOMER MARITAL STATUS
SELECT DISTINCT cst_marital_status
FROM bronze.crm_cust_info;

-- CUSTOMER GENDER
SELECT DISTINCT cst_gndr
FROM bronze.crm_cust_info;

-- PRODUCT LINE
SELECT DISTINCT prd_line
FROM bronze.crm_prd_info;

-- ERP CUSTOMER GENDER
SELECT DISTINCT gen
FROM bronze.erp_cust_az12;

-- COUNTRY VALUES
SELECT DISTINCT cntry
FROM bronze.erp_loc_a101;

-- PRODUCT CATEGORIES
SELECT DISTINCT cat, subcat, maintenance
FROM bronze.erp_px_cat_g1v2;


-- 5. DATE VALIDATION CHECKS
PRINT '====================================';
PRINT '5. DATE VALIDATION CHECKS';
PRINT '====================================';

-- CUSTOMER CREATION DATES IN THE FUTURE
SELECT *
FROM bronze.crm_cust_info
WHERE cst_create_date > GETDATE();

-- PRODUCT START AND END DATE ORDER
SELECT *
FROM bronze.crm_prd_info
WHERE prd_start_dt IS NOT NULL
  AND prd_end_dt IS NOT NULL
  AND prd_start_dt > prd_end_dt;

-- SALES DATE VALUES
-- Source sales dates are stored as INT in the Bronze table.
-- This check identifies non-positive date keys.
SELECT *
FROM bronze.crm_sales_details
WHERE sls_order_dt <= 0
   OR sls_ship_dt <= 0
   OR sls_due_dt <= 0;

-- CUSTOMER BIRTH DATES IN THE FUTURE
SELECT *
FROM bronze.erp_cust_az12
WHERE bdate > CAST(GETDATE() AS DATE);


-- 6. REFERENTIAL INTEGRITY / SOURCE KEY CHECKS
PRINT '====================================';
PRINT '6. SOURCE KEY CHECKS';
PRINT '====================================';

-- SALES WITHOUT MATCHING CRM CUSTOMER
SELECT s.*
FROM bronze.crm_sales_details s
LEFT JOIN bronze.crm_cust_info c
    ON s.sls_cust_id = c.cst_id
WHERE c.cst_id IS NULL;

-- SALES WITHOUT MATCHING CRM PRODUCT
SELECT s.*
FROM bronze.crm_sales_details s
LEFT JOIN bronze.crm_prd_info p
    ON s.sls_prd_key = p.prd_key
WHERE p.prd_key IS NULL;

-- PRODUCTS WITHOUT MATCHING ERP CATEGORY
SELECT p.*
FROM bronze.crm_prd_info p
LEFT JOIN bronze.erp_px_cat_g1v2 e
    ON p.prd_key LIKE '%' + e.id
WHERE e.id IS NULL;

-- ERP CUSTOMERS WITHOUT MATCHING CRM CUSTOMER KEYS
SELECT e.*
FROM bronze.erp_cust_az12 e
LEFT JOIN bronze.crm_cust_info c
    ON e.cid = c.cst_key
WHERE c.cst_key IS NULL;

-- ERP LOCATIONS WITHOUT MATCHING CRM CUSTOMER KEYS
SELECT e.*
FROM bronze.erp_loc_a101 e
LEFT JOIN bronze.crm_cust_info c
    ON e.cid = c.cst_key
WHERE c.cst_key IS NULL;


-- 7. BUSINESS VALUE CHECKS
PRINT '====================================';
PRINT '7. BUSINESS VALUE CHECKS';
PRINT '====================================';

-- NEGATIVE PRODUCT COSTS
SELECT *
FROM bronze.crm_prd_info
WHERE prd_cost < 0;

-- INVALID SALES VALUES
SELECT *
FROM bronze.crm_sales_details
WHERE sls_sales < 0
   OR sls_quantity <= 0
   OR sls_price < 0;

-- SALES AMOUNT CONSISTENCY
SELECT *
FROM bronze.crm_sales_details
WHERE sls_sales <> sls_quantity * ABS(sls_price);


-- 8. EMPTY OR BLANK TEXT CHECKS
PRINT '====================================';
PRINT '8. EMPTY OR BLANK TEXT CHECKS';
PRINT '====================================';

-- CUSTOMER NAMES
SELECT *
FROM bronze.crm_cust_info
WHERE LTRIM(RTRIM(cst_firstname)) = ''
   OR LTRIM(RTRIM(cst_lastname)) = '';

-- PRODUCT NAMES
SELECT *
FROM bronze.crm_prd_info
WHERE LTRIM(RTRIM(prd_nm)) = '';

-- ERP COUNTRY VALUES
SELECT *
FROM bronze.erp_loc_a101
WHERE LTRIM(RTRIM(cntry)) = '';

-- ERP PRODUCT CATEGORY VALUES
SELECT *
FROM bronze.erp_px_cat_g1v2
WHERE LTRIM(RTRIM(cat)) = ''
   OR LTRIM(RTRIM(subcat)) = '';


PRINT '====================================';
PRINT 'BRONZE LAYER QUALITY CHECKS COMPLETED';
PRINT '====================================';

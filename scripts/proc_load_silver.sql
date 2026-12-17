/*
===============================================================================
SILVER LAYER - DATA LOADING
===============================================================================
Purpose:
    Creates/updates the silver.load_silver stored procedure.
    The procedure transforms and loads data from Bronze tables into Silver
    tables for CRM and ERP datasets.

Process:
    1. Truncates each Silver table.
    2. Inserts cleaned and transformed data from the corresponding Bronze table.
    3. Prints table-level and total load durations.
    4. Handles errors using TRY...CATCH.

Note:
    This script follows the SQL logic supplied for the project. Review and test
    the procedure in your SQL Server database before running it in production.
===============================================================================
*/

PRINT '===============================';
PRINT 'Loading Silver Layer';
PRINT '===============================';

GO

CREATE OR ALTER PROCEDURE silver.load_silver
AS
BEGIN
    DECLARE
        @START_TIME DATETIME,
        @END_TIME DATETIME,
        @BATCH_START_TIME DATETIME,
        @BATCH_END_TIME DATETIME;

    BEGIN TRY
        SET @BATCH_START_TIME = GETDATE();

        PRINT '-------------------------------';
        PRINT 'Loading CRM tables';
        PRINT '-------------------------------';

        -- 1. Load CRM Customer Information
        SET @START_TIME = GETDATE();

        PRINT 'Truncating silver.crm_cust_info';
        TRUNCATE TABLE silver.crm_cust_info;

        PRINT 'Inserting data into silver.crm_cust_info';

        INSERT INTO silver.crm_cust_info (
            cst_id,
            cst_key,
            cst_firstname,
            cst_lastname,
            cst_marital_status,
            cst_gndr,
            cst_create_date
        )
        SELECT
            cst_id,
            cst_key,
            TRIM(cst_firstname) AS cst_firstname,
            TRIM(cst_lastname) AS cst_lastname,
            CASE
                WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
                WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
                ELSE 'n/a'
            END AS cst_marital_status,
            CASE
                WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
                WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
                ELSE 'Others'
            END AS cst_gndr,
            cst_create_date
        FROM (
            SELECT
                *,
                ROW_NUMBER() OVER (
                    PARTITION BY cst_id
                    ORDER BY cst_create_date DESC
                ) AS flag_last
            FROM bronze.crm_cust_info
        ) AS t
        WHERE flag_last = 1;

        SET @END_TIME = GETDATE();

        PRINT '>> Load duration: '
            + CAST(DATEDIFF(SECOND, @START_TIME, @END_TIME) AS NVARCHAR)
            + ' seconds';
        PRINT '-----------';

        SELECT * FROM silver.crm_cust_info;

        -- 2. Load CRM Product Information
        SET @START_TIME = GETDATE();

        PRINT 'Truncating silver.crm_prd_info';
        TRUNCATE TABLE silver.crm_prd_info;

        PRINT 'Inserting data into silver.crm_prd_info';

        INSERT INTO silver.crm_prd_info (
            prd_id,
            cat_id,
            prd_key,
            prd_nm,
            prd_cost,
            prd_line,
            prd_start_dt,
            prd_end_dt
        )
        SELECT
            prd_id,
            REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_') AS cat_id,
            SUBSTRING(prd_key, 7, LEN(prd_key)) AS prd_key,
            prd_nm,
            ISNULL(prd_cost, 0) AS prd_cost,
            CASE
                WHEN UPPER(TRIM(prd_line)) = 'M' THEN 'Mountain'
                WHEN UPPER(TRIM(prd_line)) = 'R' THEN 'Road'
                WHEN UPPER(TRIM(prd_line)) = 'S' THEN 'Sales'
                WHEN UPPER(TRIM(prd_line)) = 'T' THEN 'Touring'
                ELSE 'n/a'
            END AS prd_line,
            CAST(prd_start_dt AS DATE) AS prd_start_dt,
            CAST(
                LEAD(prd_start_dt) OVER (
                    PARTITION BY prd_key
                    ORDER BY prd_start_dt ASC
                ) - 1 AS DATE
            ) AS prd_end_dt
        FROM bronze.crm_prd_info;

        SET @END_TIME = GETDATE();

        PRINT '>> Load duration: '
            + CAST(DATEDIFF(SECOND, @START_TIME, @END_TIME) AS NVARCHAR)
            + ' seconds';
        PRINT '-----------';

        SELECT * FROM silver.crm_prd_info;

        -- 3. Load CRM Sales Details
        SET @START_TIME = GETDATE();

        PRINT 'Truncating silver.crm_sales_details';
        TRUNCATE TABLE silver.crm_sales_details;

        PRINT 'Inserting data into silver.crm_sales_details';

        INSERT INTO silver.crm_sales_details (
            sls_ord_num,
            sls_prd_key,
            sls_cust_id,
            sls_order_dt,
            sls_ship_dt,
            sls_due_dt,
            sls_sales,
            sls_quantity,
            sls_price
        )
        SELECT
            sls_ord_num,
            sls_prd_key,
            sls_cust_id,
            CASE
                WHEN sls_order_dt = 0 OR LEN(sls_order_dt) != 8 THEN NULL
                ELSE CAST(CAST(sls_order_dt AS VARCHAR) AS DATE)
            END AS sls_order_dt,
            CASE
                WHEN sls_ship_dt = 0 OR LEN(sls_ship_dt) != 8 THEN NULL
                ELSE CAST(CAST(sls_ship_dt AS VARCHAR) AS DATE)
            END AS sls_ship_dt,
            CASE
                WHEN sls_due_dt = 0 OR LEN(sls_due_dt) != 8 THEN NULL
                ELSE CAST(CAST(sls_due_dt AS VARCHAR) AS DATE)
            END AS sls_due_dt,
            CASE
                WHEN sls_sales IS NULL
                    OR sls_sales <= 0
                    OR sls_sales != sls_quantity * ABS(sls_price)
                THEN sls_quantity * ABS(sls_price)
                ELSE sls_sales
            END AS sls_sales,
            sls_quantity,
            CASE
                WHEN sls_price IS NULL OR sls_price <= 0
                    THEN sls_price / NULLIF(sls_quantity, 0)
                ELSE sls_price
            END AS sls_price
        FROM bronze.crm_sales_details;

        SET @END_TIME = GETDATE();

        PRINT '>> Load duration: '
            + CAST(DATEDIFF(SECOND, @START_TIME, @END_TIME) AS NVARCHAR)
            + ' seconds';
        PRINT '-----------';

        SELECT * FROM silver.crm_sales_details;

        PRINT '-------------------------------';
        PRINT 'Loading ERP tables';
        PRINT '-------------------------------';

        -- 4. Load ERP Customer Information
        SET @START_TIME = GETDATE();

        PRINT 'Truncating silver.erp_cust_az12';
        TRUNCATE TABLE silver.erp_cust_az12;

        PRINT 'Inserting data into silver.erp_cust_az12';

        INSERT INTO silver.erp_cust_az12 (
            cid,
            bdate,
            gen
        )
        SELECT
            CASE
                WHEN cid LIKE 'NAS%' THEN SUBSTRING(cid, 4, LEN(cid))
                ELSE cid
            END AS cid,
            CASE
                WHEN bdate > GETDATE() THEN NULL
                ELSE bdate
            END AS bdate,
            CASE
                WHEN UPPER(TRIM(gen)) IN ('F', 'FEMALE') THEN 'Female'
                WHEN UPPER(TRIM(gen)) IN ('M', 'MALE') THEN 'Male'
                ELSE 'n/a'
            END AS gen
        FROM bronze.erp_cust_az12;

        SET @END_TIME = GETDATE();

        PRINT '>> Load duration: '
            + CAST(DATEDIFF(SECOND, @START_TIME, @END_TIME) AS NVARCHAR)
            + ' seconds';
        PRINT '-----------';

        SELECT * FROM silver.erp_cust_az12;

        -- 5. Load ERP Location Information
        SET @START_TIME = GETDATE();

        PRINT 'Truncating silver.erp_loc_a101';
        TRUNCATE TABLE silver.erp_loc_a101;

        PRINT 'Inserting data into silver.erp_loc_a101';

        INSERT INTO silver.erp_loc_a101 (
            cid,
            cntry
        )
        SELECT
            REPLACE(cid, '-', '') AS cid,
            CASE
                WHEN TRIM(cntry) = 'DE' THEN 'Germany'
                WHEN TRIM(cntry) IN ('US', 'USA') THEN 'United States'
                WHEN TRIM(cntry) = '' OR cntry IS NULL THEN 'n/a'
                ELSE TRIM(cntry)
            END AS cntry
        FROM bronze.erp_loc_a101;

        SET @END_TIME = GETDATE();

        PRINT '>> Load duration: '
            + CAST(DATEDIFF(SECOND, @START_TIME, @END_TIME) AS NVARCHAR)
            + ' seconds';
        PRINT '-----------';

        SELECT * FROM silver.erp_loc_a101;

        -- 6. Load ERP Product Category Information
        SET @START_TIME = GETDATE();

        PRINT 'Truncating silver.erp_px_cat_g1v2';
        TRUNCATE TABLE silver.erp_px_cat_g1v2;

        PRINT 'Inserting data into silver.erp_px_cat_g1v2';

        INSERT INTO silver.erp_px_cat_g1v2 (
            id,
            cat,
            subcat,
            maintenance
        )
        SELECT
            id,
            cat,
            subcat,
            maintenance
        FROM bronze.erp_px_cat_g1v2;

        SET @END_TIME = GETDATE();

        PRINT '>> Load duration: '
            + CAST(DATEDIFF(SECOND, @START_TIME, @END_TIME) AS NVARCHAR)
            + ' seconds';
        PRINT '-----------';

        SELECT * FROM silver.erp_px_cat_g1v2;

        -- Batch completion summary
        SET @BATCH_END_TIME = GETDATE();

        PRINT '============================================';
        PRINT 'Loading Silver Layer is completed';
        PRINT ' - Total load duration: '
            + CAST(
                DATEDIFF(SECOND, @BATCH_START_TIME, @BATCH_END_TIME)
                AS NVARCHAR
            )
            + ' seconds';
        PRINT '============================================';

    END TRY
    BEGIN CATCH
        PRINT '===============================================';
        PRINT 'Error occurred during loading Silver Layer';
        PRINT 'Error message: ' + ERROR_MESSAGE();
        PRINT 'Error number: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10));
        PRINT 'Error state: ' + CAST(ERROR_STATE() AS NVARCHAR(10));
        PRINT '===============================================';
    END CATCH
END;
GO

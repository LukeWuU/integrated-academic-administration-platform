-- Student Information Management System
-- Application account and database privilege verification

USE sims;


-- Verify the authenticated account
SELECT
    CURRENT_USER() AS authenticated_account,
    DATABASE() AS current_database,
    VERSION() AS server_version;


-- Verify granted privileges
SHOW GRANTS;


-- Verify application table visibility
SELECT
    TABLE_NAME AS table_name,
    ENGINE AS storage_engine
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'
    AND TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_NAME;


-- Verify account identity
SELECT
    'Application Account' AS test_name,
    CASE
        WHEN CURRENT_USER() = 'sims_app@127.0.0.1'
        THEN 'PASS'
        ELSE 'FAIL'
    END AS result;


-- Verify database selection
SELECT
    'Database Selection' AS test_name,
    CASE
        WHEN DATABASE() = 'sims'
        THEN 'PASS'
        ELSE 'FAIL'
    END AS result;


-- Verify table accessibility
SELECT
    'Table Accessibility' AS test_name,
    COUNT(*) AS actual_value,
    21 AS expected_value,
    CASE
        WHEN COUNT(*) = 21 THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'
    AND TABLE_TYPE = 'BASE TABLE';


-- Generate an isolated test record identifier
SET @test_role_id = REPLACE(UUID(), '-', '');


-- Begin a temporary data access transaction
START TRANSACTION;


-- Verify INSERT permission
INSERT INTO role_info (
    role_id,
    role_name,
    account_type,
    remark
) VALUES (
    @test_role_id,
    'Database Access Test',
    'STUDENT',
    'Temporary transaction record'
);

SET @insert_count = ROW_COUNT();

SELECT
    'INSERT Permission' AS test_name,
    @insert_count AS affected_rows,
    CASE
        WHEN @insert_count = 1 THEN 'PASS'
        ELSE 'FAIL'
    END AS result;


-- Verify SELECT permission
SELECT
    'SELECT Permission' AS test_name,
    COUNT(*) AS matched_rows,
    CASE
        WHEN COUNT(*) = 1 THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM role_info
WHERE role_id = @test_role_id;


-- Verify UPDATE permission
UPDATE role_info
SET remark = 'Updated transaction record'
WHERE role_id = @test_role_id;

SET @update_count = ROW_COUNT();

SELECT
    'UPDATE Permission' AS test_name,
    @update_count AS affected_rows,
    CASE
        WHEN @update_count = 1 THEN 'PASS'
        ELSE 'FAIL'
    END AS result;


-- Verify updated record content
SELECT
    'Updated Record Content' AS test_name,
    CASE
        WHEN COUNT(*) = 1 THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM role_info
WHERE role_id = @test_role_id
    AND remark = 'Updated transaction record';


-- Verify DELETE permission
DELETE FROM role_info
WHERE role_id = @test_role_id;

SET @delete_count = ROW_COUNT();

SELECT
    'DELETE Permission' AS test_name,
    @delete_count AS affected_rows,
    CASE
        WHEN @delete_count = 1 THEN 'PASS'
        ELSE 'FAIL'
    END AS result;


-- Create a record for rollback verification
INSERT INTO role_info (
    role_id,
    role_name,
    account_type,
    remark
) VALUES (
    @test_role_id,
    'Transaction Rollback Test',
    'STUDENT',
    'Temporary rollback record'
);


-- Roll back all temporary changes
ROLLBACK;


-- Verify transaction rollback
SELECT
    'Transaction Rollback' AS test_name,
    COUNT(*) AS remaining_records,
    CASE
        WHEN COUNT(*) = 0 THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM role_info
WHERE role_id = @test_role_id;


-- Verify the initial data state
SELECT
    'Initial Data Preservation' AS test_name,
    COUNT(*) AS remaining_records,
    CASE
        WHEN COUNT(*) = 0 THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM role_info;

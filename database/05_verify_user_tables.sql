-- Student Information Management System
-- User and access control schema verification

USE sims;

-- Verify table definitions
SELECT
    TABLE_NAME AS table_name,
    ENGINE AS storage_engine,
    TABLE_COLLATION AS collation
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'
ORDER BY TABLE_NAME;

-- Verify column definitions
SELECT
    TABLE_NAME AS table_name,
    COLUMN_NAME AS column_name,
    COLUMN_TYPE AS column_type,
    IS_NULLABLE AS nullable,
    COLUMN_KEY AS column_key,
    COLUMN_DEFAULT AS default_value,
    EXTRA AS extra
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'sims'
    AND TABLE_NAME IN (
        'student_info',
        'teacher_info',
        'administrator_info',
        'role_info',
        'permission_info',
        'role_permission',
        'user_account'
    )
ORDER BY TABLE_NAME, ORDINAL_POSITION;

-- Verify primary keys
SELECT
    TABLE_NAME AS table_name,
    COLUMN_NAME AS primary_key_column,
    ORDINAL_POSITION AS key_position
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_NAME = 'PRIMARY'
ORDER BY TABLE_NAME, ORDINAL_POSITION;

-- Verify foreign key relationships
SELECT
    TABLE_NAME AS child_table,
    CONSTRAINT_NAME AS constraint_name,
    COLUMN_NAME AS child_column,
    REFERENCED_TABLE_NAME AS parent_table,
    REFERENCED_COLUMN_NAME AS parent_column
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'sims'
    AND REFERENCED_TABLE_NAME IS NOT NULL
ORDER BY TABLE_NAME, CONSTRAINT_NAME, ORDINAL_POSITION;

-- Verify unique constraints
SELECT
    TABLE_NAME AS table_name,
    CONSTRAINT_NAME AS constraint_name
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'UNIQUE'
ORDER BY TABLE_NAME, CONSTRAINT_NAME;

-- Verify check constraints
SELECT
    tc.TABLE_NAME AS table_name,
    tc.CONSTRAINT_NAME AS constraint_name,
    tc.ENFORCED AS enforced,
    cc.CHECK_CLAUSE AS check_clause
FROM information_schema.TABLE_CONSTRAINTS tc
JOIN information_schema.CHECK_CONSTRAINTS cc
    ON tc.CONSTRAINT_SCHEMA = cc.CONSTRAINT_SCHEMA
    AND tc.CONSTRAINT_NAME = cc.CONSTRAINT_NAME
WHERE tc.TABLE_SCHEMA = 'sims'
    AND tc.CONSTRAINT_TYPE = 'CHECK'
ORDER BY tc.TABLE_NAME, tc.CONSTRAINT_NAME;

-- Verify initial row counts
SELECT 'college_info' AS table_name, COUNT(*) AS row_count
FROM college_info
UNION ALL
SELECT 'major_info', COUNT(*) FROM major_info
UNION ALL
SELECT 'class_info', COUNT(*) FROM class_info
UNION ALL
SELECT 'dormitory_info', COUNT(*) FROM dormitory_info
UNION ALL
SELECT 'student_info', COUNT(*) FROM student_info
UNION ALL
SELECT 'teacher_info', COUNT(*) FROM teacher_info
UNION ALL
SELECT 'administrator_info', COUNT(*) FROM administrator_info
UNION ALL
SELECT 'role_info', COUNT(*) FROM role_info
UNION ALL
SELECT 'permission_info', COUNT(*) FROM permission_info
UNION ALL
SELECT 'role_permission', COUNT(*) FROM role_permission
UNION ALL
SELECT 'user_account', COUNT(*) FROM user_account;

-- Verify cumulative schema statistics
SELECT
    'Total Tables' AS metric,
    COUNT(*) AS actual_value,
    11 AS expected_value
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'

UNION ALL

SELECT 'Total Columns', COUNT(*), 76
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'sims'

UNION ALL

SELECT 'Primary Keys', COUNT(*), 11
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'PRIMARY KEY'

UNION ALL

SELECT 'Foreign Key Constraints', COUNT(*), 14
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'FOREIGN KEY'

UNION ALL

SELECT 'Unique Constraints', COUNT(*), 8
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'UNIQUE'

UNION ALL

SELECT 'Check Constraints', COUNT(*), 4
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'CHECK';

-- Execute schema verification tests
WITH verification_results AS (
    SELECT
        'Total Tables' AS test_name,
        COUNT(*) = 11 AS passed
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'

    UNION ALL

    SELECT 'Total Columns', COUNT(*) = 76
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'

    UNION ALL

    SELECT 'Primary Keys', COUNT(*) = 11
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'PRIMARY KEY'

    UNION ALL

    SELECT 'Foreign Key Constraints', COUNT(*) = 14
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'FOREIGN KEY'

    UNION ALL

    SELECT 'Unique Constraints', COUNT(*) = 8
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'UNIQUE'

    UNION ALL

    SELECT 'Check Constraints', COUNT(*) = 4
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'CHECK'
        AND ENFORCED = 'YES'

    UNION ALL

    SELECT 'InnoDB Storage Engine', COUNT(*) = 11
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND ENGINE = 'InnoDB'

    UNION ALL

    SELECT 'Database Collation', COUNT(*) = 11
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_COLLATION = 'utf8mb4_0900_ai_ci'

    UNION ALL

    SELECT 'Password Hash Storage', COUNT(*) = 1
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'user_account'
        AND COLUMN_NAME = 'password_hash'
        AND DATA_TYPE = 'varchar'
        AND CHARACTER_MAXIMUM_LENGTH = 255
        AND IS_NULLABLE = 'NO'
        AND COLLATION_NAME = 'ascii_bin'

    UNION ALL

    SELECT 'Account Auto Increment', COUNT(*) = 1
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'user_account'
        AND COLUMN_NAME = 'account_id'
        AND EXTRA LIKE '%auto_increment%'

    UNION ALL

    SELECT 'Empty Initial Tables', (
        (SELECT COUNT(*) FROM college_info) +
        (SELECT COUNT(*) FROM major_info) +
        (SELECT COUNT(*) FROM class_info) +
        (SELECT COUNT(*) FROM dormitory_info) +
        (SELECT COUNT(*) FROM student_info) +
        (SELECT COUNT(*) FROM teacher_info) +
        (SELECT COUNT(*) FROM administrator_info) +
        (SELECT COUNT(*) FROM role_info) +
        (SELECT COUNT(*) FROM permission_info) +
        (SELECT COUNT(*) FROM role_permission) +
        (SELECT COUNT(*) FROM user_account)
    ) = 0
)

SELECT
    test_name,
    CASE
        WHEN passed THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM verification_results;


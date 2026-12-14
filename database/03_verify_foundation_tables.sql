-- Student Information Management System
-- Foundation table structure verification

USE sims;

-- Verify table availability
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
    COLUMN_DEFAULT AS default_value
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'sims'
ORDER BY TABLE_NAME, ORDINAL_POSITION;

-- Verify primary keys
SELECT
    TABLE_NAME AS table_name,
    COLUMN_NAME AS primary_key_column
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_NAME = 'PRIMARY'
ORDER BY TABLE_NAME;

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

-- Verify table row counts
SELECT 'college_info' AS table_name, COUNT(*) AS row_count
FROM college_info
UNION ALL
SELECT 'major_info', COUNT(*) FROM major_info
UNION ALL
SELECT 'class_info', COUNT(*) FROM class_info
UNION ALL
SELECT 'dormitory_info', COUNT(*) FROM dormitory_info;

-- Validate the foundation schema
SELECT
    'Foundation Tables' AS test_name,
    CASE WHEN COUNT(*) = 4 THEN 'PASS' ELSE 'FAIL' END AS result
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'
    AND TABLE_NAME IN (
        'college_info',
        'major_info',
        'class_info',
        'dormitory_info'
    )

UNION ALL

SELECT
    'Primary Keys',
    CASE WHEN COUNT(*) = 4 THEN 'PASS' ELSE 'FAIL' END
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'PRIMARY KEY'

UNION ALL

SELECT
    'Foreign Key Constraints',
    CASE WHEN COUNT(*) = 3 THEN 'PASS' ELSE 'FAIL' END
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'FOREIGN KEY'

UNION ALL

SELECT
    'InnoDB Storage Engine',
    CASE WHEN COUNT(*) = 4 THEN 'PASS' ELSE 'FAIL' END
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'
    AND ENGINE = 'InnoDB'

UNION ALL

SELECT
    'Database Collation',
    CASE WHEN COUNT(*) = 4 THEN 'PASS' ELSE 'FAIL' END
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'
    AND TABLE_COLLATION = 'utf8mb4_0900_ai_ci'

UNION ALL

SELECT
    'Unique Constraints',
    CASE WHEN COUNT(*) = 2 THEN 'PASS' ELSE 'FAIL' END
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'UNIQUE'

UNION ALL

SELECT
    'Check Constraints',
    CASE WHEN COUNT(*) = 1 THEN 'PASS' ELSE 'FAIL' END
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_TYPE = 'CHECK'

UNION ALL

SELECT
    'Empty Initial Tables',
    CASE WHEN (
        (SELECT COUNT(*) FROM college_info) +
        (SELECT COUNT(*) FROM major_info) +
        (SELECT COUNT(*) FROM class_info) +
        (SELECT COUNT(*) FROM dormitory_info)
    ) = 0 THEN 'PASS' ELSE 'FAIL' END;

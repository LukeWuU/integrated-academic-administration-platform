-- Student Information Management System
-- Academic table structure verification

USE sims;

-- Verify table availability
SELECT
    TABLE_NAME AS table_name,
    ENGINE AS storage_engine,
    TABLE_COLLATION AS collation
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'
ORDER BY TABLE_NAME;


-- Verify academic column definitions
SELECT
    TABLE_NAME AS table_name,
    COLUMN_NAME AS column_name,
    COLUMN_TYPE AS column_type,
    IS_NULLABLE AS nullable,
    COLUMN_KEY AS column_key,
    COLUMN_DEFAULT AS default_value
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'sims'
    AND TABLE_NAME IN (
        'book_info',
        'course_info',
        'lesson_info',
        'grade_info'
    )
ORDER BY TABLE_NAME, ORDINAL_POSITION;


-- Verify academic primary keys
SELECT
    TABLE_NAME AS table_name,
    COLUMN_NAME AS primary_key_column,
    ORDINAL_POSITION AS key_position
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_NAME = 'PRIMARY'
    AND TABLE_NAME IN (
        'book_info',
        'course_info',
        'lesson_info',
        'grade_info'
    )
ORDER BY TABLE_NAME, ORDINAL_POSITION;


-- Verify academic foreign key relationships
SELECT
    TABLE_NAME AS child_table,
    CONSTRAINT_NAME AS constraint_name,
    COLUMN_NAME AS child_column,
    REFERENCED_TABLE_NAME AS parent_table,
    REFERENCED_COLUMN_NAME AS parent_column
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'sims'
    AND REFERENCED_TABLE_NAME IS NOT NULL
    AND TABLE_NAME IN (
        'book_info',
        'course_info',
        'lesson_info',
        'grade_info'
    )
ORDER BY TABLE_NAME, CONSTRAINT_NAME, ORDINAL_POSITION;


-- Verify academic check constraints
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
    AND tc.TABLE_NAME IN (
        'book_info',
        'course_info',
        'lesson_info',
        'grade_info'
    )
ORDER BY tc.TABLE_NAME, tc.CONSTRAINT_NAME;


-- Verify academic row counts
SELECT 'book_info' AS table_name, COUNT(*) AS row_count
FROM book_info
UNION ALL
SELECT 'course_info', COUNT(*) FROM course_info
UNION ALL
SELECT 'lesson_info', COUNT(*) FROM lesson_info
UNION ALL
SELECT 'grade_info', COUNT(*) FROM grade_info;


-- Verify cumulative schema statistics
WITH schema_metrics AS (

    SELECT
        'Total Tables' AS metric,
        COUNT(*) AS actual_value,
        15 AS expected_value
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_TYPE = 'BASE TABLE'

    UNION ALL

    SELECT 'Total Columns', COUNT(*), 102
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'

    UNION ALL

    SELECT 'Primary Keys', COUNT(*), 15
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'PRIMARY KEY'

    UNION ALL

    SELECT 'Foreign Key Constraints', COUNT(*), 20
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'FOREIGN KEY'

    UNION ALL

    SELECT 'Foreign Key Column Mappings', COUNT(*), 25
    FROM information_schema.KEY_COLUMN_USAGE
    WHERE TABLE_SCHEMA = 'sims'
        AND REFERENCED_TABLE_NAME IS NOT NULL

    UNION ALL

    SELECT 'Unique Constraints', COUNT(*), 8
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'UNIQUE'

    UNION ALL

    SELECT 'Enforced Check Constraints', COUNT(*), 8
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'CHECK'
        AND ENFORCED = 'YES'

    UNION ALL

    SELECT 'InnoDB Storage Engine', COUNT(*), 15
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND ENGINE = 'InnoDB'

    UNION ALL

    SELECT 'Database Collation', COUNT(*), 15
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_COLLATION = 'utf8mb4_0900_ai_ci'

    UNION ALL

    SELECT
        'Academic Data Records',
        (
            (SELECT COUNT(*) FROM book_info) +
            (SELECT COUNT(*) FROM course_info) +
            (SELECT COUNT(*) FROM lesson_info) +
            (SELECT COUNT(*) FROM grade_info)
        ),
        0

    UNION ALL

    SELECT 'Grade Score Definition', COUNT(*), 1
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'grade_info'
        AND COLUMN_NAME = 'score'
        AND DATA_TYPE = 'decimal'
        AND NUMERIC_PRECISION = 5
        AND NUMERIC_SCALE = 2
        AND IS_NULLABLE = 'YES'

    UNION ALL

    SELECT 'Textbook Price Definition', COUNT(*), 1
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'book_info'
        AND COLUMN_NAME = 'price'
        AND DATA_TYPE = 'decimal'
        AND NUMERIC_PRECISION = 10
        AND NUMERIC_SCALE = 2
)

SELECT
    metric,
    actual_value,
    expected_value,
    CASE
        WHEN actual_value = expected_value THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM schema_metrics;

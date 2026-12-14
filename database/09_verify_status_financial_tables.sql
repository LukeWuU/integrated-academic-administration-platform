-- Student Information Management System
-- Enrollment and financial table structure verification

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
    AND TABLE_NAME IN (
        'status_info',
        'tuition_info',
        'scholarship_info'
    )
ORDER BY TABLE_NAME, ORDINAL_POSITION;


-- Verify primary and unique key definitions
SELECT
    TABLE_NAME AS table_name,
    INDEX_NAME AS index_name,
    COLUMN_NAME AS column_name,
    SEQ_IN_INDEX AS key_position
FROM information_schema.STATISTICS
WHERE TABLE_SCHEMA = 'sims'
    AND NON_UNIQUE = 0
    AND TABLE_NAME IN (
        'status_info',
        'tuition_info',
        'scholarship_info'
    )
ORDER BY TABLE_NAME, INDEX_NAME, SEQ_IN_INDEX;


-- Verify student relationships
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
        'status_info',
        'tuition_info',
        'scholarship_info'
    )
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
    AND tc.TABLE_NAME IN (
        'status_info',
        'tuition_info',
        'scholarship_info'
    )
ORDER BY tc.TABLE_NAME, tc.CONSTRAINT_NAME;


-- Verify initial row counts
SELECT 'status_info' AS table_name, COUNT(*) AS row_count
FROM status_info
UNION ALL
SELECT 'tuition_info', COUNT(*) FROM tuition_info
UNION ALL
SELECT 'scholarship_info', COUNT(*) FROM scholarship_info;


-- Verify cumulative schema statistics
WITH schema_metrics AS (

    SELECT
        'Total Tables' AS metric,
        COUNT(*) AS actual_value,
        18 AS expected_value
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_TYPE = 'BASE TABLE'

    UNION ALL

    SELECT 'Total Columns', COUNT(*), 127
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'

    UNION ALL

    SELECT 'Primary Keys', COUNT(*), 18
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'PRIMARY KEY'

    UNION ALL

    SELECT 'Foreign Key Constraints', COUNT(*), 23
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'FOREIGN KEY'

    UNION ALL

    SELECT 'Foreign Key Column Mappings', COUNT(*), 28
    FROM information_schema.KEY_COLUMN_USAGE
    WHERE TABLE_SCHEMA = 'sims'
        AND REFERENCED_TABLE_NAME IS NOT NULL

    UNION ALL

    SELECT 'Unique Constraints', COUNT(*), 11
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'UNIQUE'

    UNION ALL

    SELECT 'Enforced Check Constraints', COUNT(*), 11
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'CHECK'
        AND ENFORCED = 'YES'

    UNION ALL

    SELECT 'InnoDB Storage Engine', COUNT(*), 18
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND ENGINE = 'InnoDB'

    UNION ALL

    SELECT 'Database Collation', COUNT(*), 18
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_COLLATION = 'utf8mb4_0900_ai_ci'

    UNION ALL

    SELECT 'Student Foreign Keys', COUNT(*), 3
    FROM information_schema.KEY_COLUMN_USAGE
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME IN (
            'status_info',
            'tuition_info',
            'scholarship_info'
        )
        AND COLUMN_NAME = 'student_id'
        AND REFERENCED_TABLE_SCHEMA = 'sims'
        AND REFERENCED_TABLE_NAME = 'student_info'
        AND REFERENCED_COLUMN_NAME = 'student_id'

    UNION ALL

    SELECT 'Student Unique Relationships', COUNT(*), 3
    FROM (
        SELECT TABLE_NAME, INDEX_NAME
        FROM information_schema.STATISTICS
        WHERE TABLE_SCHEMA = 'sims'
            AND NON_UNIQUE = 0
            AND TABLE_NAME IN (
                'status_info',
                'tuition_info',
                'scholarship_info'
            )
        GROUP BY TABLE_NAME, INDEX_NAME
        HAVING COUNT(*) = 1
            AND MAX(COLUMN_NAME) = 'student_id'
    ) AS unique_student_indexes

    UNION ALL

    SELECT 'Required Student References', COUNT(*), 3
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME IN (
            'status_info',
            'tuition_info',
            'scholarship_info'
        )
        AND COLUMN_NAME = 'student_id'
        AND IS_NULLABLE = 'NO'

    UNION ALL

    SELECT 'Financial Amount Definitions', COUNT(*), 2
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME IN (
            'tuition_info',
            'scholarship_info'
        )
        AND COLUMN_NAME = 'amount'
        AND DATA_TYPE = 'decimal'
        AND NUMERIC_PRECISION = 10
        AND NUMERIC_SCALE = 2
        AND IS_NULLABLE = 'NO'

    UNION ALL

    SELECT 'Enrollment Date Definitions', COUNT(*), 2
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'status_info'
        AND COLUMN_NAME IN (
            'enrollment_date',
            'graduation_date'
        )
        AND DATA_TYPE = 'date'

    UNION ALL

    SELECT
        'Status and Financial Records',
        (
            (SELECT COUNT(*) FROM status_info) +
            (SELECT COUNT(*) FROM tuition_info) +
            (SELECT COUNT(*) FROM scholarship_info)
        ),
        0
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

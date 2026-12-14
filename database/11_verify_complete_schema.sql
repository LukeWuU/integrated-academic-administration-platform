-- Student Information Management System
-- Complete database schema verification

USE sims;


-- Verify all database tables
SELECT
    TABLE_NAME AS table_name,
    ENGINE AS storage_engine,
    TABLE_COLLATION AS collation
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'sims'
    AND TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_NAME;


-- Verify moral assessment column definitions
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
        'moral_info',
        'moral_indicator_info',
        'student_moral_record'
    )
ORDER BY TABLE_NAME, ORDINAL_POSITION;


-- Verify all primary keys
SELECT
    TABLE_NAME AS table_name,
    COLUMN_NAME AS primary_key_column,
    ORDINAL_POSITION AS key_position
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'sims'
    AND CONSTRAINT_NAME = 'PRIMARY'
ORDER BY TABLE_NAME, ORDINAL_POSITION;


-- Verify all foreign key relationships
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


-- Verify enforced check constraints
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


-- Verify column counts by table
SELECT
    TABLE_NAME AS table_name,
    COUNT(*) AS column_count
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'sims'
GROUP BY TABLE_NAME
ORDER BY TABLE_NAME;


-- Verify exact initial row counts
SELECT 'administrator_info' AS table_name, COUNT(*) AS row_count
FROM administrator_info
UNION ALL
SELECT 'book_info', COUNT(*) FROM book_info
UNION ALL
SELECT 'class_info', COUNT(*) FROM class_info
UNION ALL
SELECT 'college_info', COUNT(*) FROM college_info
UNION ALL
SELECT 'course_info', COUNT(*) FROM course_info
UNION ALL
SELECT 'dormitory_info', COUNT(*) FROM dormitory_info
UNION ALL
SELECT 'grade_info', COUNT(*) FROM grade_info
UNION ALL
SELECT 'lesson_info', COUNT(*) FROM lesson_info
UNION ALL
SELECT 'major_info', COUNT(*) FROM major_info
UNION ALL
SELECT 'moral_indicator_info', COUNT(*) FROM moral_indicator_info
UNION ALL
SELECT 'moral_info', COUNT(*) FROM moral_info
UNION ALL
SELECT 'permission_info', COUNT(*) FROM permission_info
UNION ALL
SELECT 'role_info', COUNT(*) FROM role_info
UNION ALL
SELECT 'role_permission', COUNT(*) FROM role_permission
UNION ALL
SELECT 'scholarship_info', COUNT(*) FROM scholarship_info
UNION ALL
SELECT 'status_info', COUNT(*) FROM status_info
UNION ALL
SELECT 'student_info', COUNT(*) FROM student_info
UNION ALL
SELECT 'student_moral_record', COUNT(*) FROM student_moral_record
UNION ALL
SELECT 'teacher_info', COUNT(*) FROM teacher_info
UNION ALL
SELECT 'tuition_info', COUNT(*) FROM tuition_info
UNION ALL
SELECT 'user_account', COUNT(*) FROM user_account;


-- Execute complete schema verification
WITH schema_metrics AS (

    SELECT
        'Total Tables' AS metric,
        COUNT(*) AS actual_value,
        21 AS expected_value
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_TYPE = 'BASE TABLE'

    UNION ALL

    SELECT 'Expected Tables', COUNT(*), 21
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_TYPE = 'BASE TABLE'
        AND TABLE_NAME IN (
            'administrator_info',
            'book_info',
            'class_info',
            'college_info',
            'course_info',
            'dormitory_info',
            'grade_info',
            'lesson_info',
            'major_info',
            'moral_indicator_info',
            'moral_info',
            'permission_info',
            'role_info',
            'role_permission',
            'scholarship_info',
            'status_info',
            'student_info',
            'student_moral_record',
            'teacher_info',
            'tuition_info',
            'user_account'
        )

    UNION ALL

    SELECT 'Total Columns', COUNT(*), 145
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'

    UNION ALL

    SELECT 'Primary Keys', COUNT(*), 21
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'PRIMARY KEY'

    UNION ALL

    SELECT 'Foreign Key Constraints', COUNT(*), 27
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'FOREIGN KEY'

    UNION ALL

    SELECT 'Foreign Key Column Mappings', COUNT(*), 32
    FROM information_schema.KEY_COLUMN_USAGE
    WHERE TABLE_SCHEMA = 'sims'
        AND REFERENCED_TABLE_NAME IS NOT NULL

    UNION ALL

    SELECT 'Unique Constraints', COUNT(*), 11
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'UNIQUE'

    UNION ALL

    SELECT 'Enforced Check Constraints', COUNT(*), 16
    FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'sims'
        AND CONSTRAINT_TYPE = 'CHECK'
        AND ENFORCED = 'YES'

    UNION ALL

    SELECT 'InnoDB Storage Engine', COUNT(*), 21
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND ENGINE = 'InnoDB'

    UNION ALL

    SELECT 'Database Collation', COUNT(*), 21
    FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_COLLATION = 'utf8mb4_0900_ai_ci'

    UNION ALL

    SELECT 'Moral Category Columns', COUNT(*), 4
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'moral_info'

    UNION ALL

    SELECT 'Moral Indicator Columns', COUNT(*), 6
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'moral_indicator_info'

    UNION ALL

    SELECT 'Moral Record Columns', COUNT(*), 8
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'student_moral_record'

    UNION ALL

    SELECT 'Moral Foreign Keys', COUNT(*), 4
    FROM information_schema.KEY_COLUMN_USAGE
    WHERE TABLE_SCHEMA = 'sims'
        AND REFERENCED_TABLE_SCHEMA = 'sims'
        AND (
            (
                TABLE_NAME = 'moral_indicator_info'
                AND COLUMN_NAME = 'moral_id'
                AND REFERENCED_TABLE_NAME = 'moral_info'
                AND REFERENCED_COLUMN_NAME = 'moral_id'
            )
            OR
            (
                TABLE_NAME = 'student_moral_record'
                AND COLUMN_NAME = 'student_id'
                AND REFERENCED_TABLE_NAME = 'student_info'
                AND REFERENCED_COLUMN_NAME = 'student_id'
            )
            OR
            (
                TABLE_NAME = 'student_moral_record'
                AND COLUMN_NAME = 'teacher_id'
                AND REFERENCED_TABLE_NAME = 'teacher_info'
                AND REFERENCED_COLUMN_NAME = 'teacher_id'
            )
            OR
            (
                TABLE_NAME = 'student_moral_record'
                AND COLUMN_NAME = 'moral_indicator_id'
                AND REFERENCED_TABLE_NAME = 'moral_indicator_info'
                AND REFERENCED_COLUMN_NAME = 'moral_indicator_id'
            )
        )

    UNION ALL

    SELECT 'Moral Record Primary Key', COUNT(*), 5
    FROM information_schema.KEY_COLUMN_USAGE
    WHERE TABLE_SCHEMA = 'sims'
        AND TABLE_NAME = 'student_moral_record'
        AND CONSTRAINT_NAME = 'PRIMARY'
        AND (
            (COLUMN_NAME = 'student_id' AND ORDINAL_POSITION = 1)
            OR
            (COLUMN_NAME = 'moral_indicator_id' AND ORDINAL_POSITION = 2)
            OR
            (COLUMN_NAME = 'teacher_id' AND ORDINAL_POSITION = 3)
            OR
            (COLUMN_NAME = 'study_year' AND ORDINAL_POSITION = 4)
            OR
            (COLUMN_NAME = 'semester' AND ORDINAL_POSITION = 5)
        )

    UNION ALL

    SELECT
        'Total Initial Records',
        (
            (SELECT COUNT(*) FROM administrator_info) +
            (SELECT COUNT(*) FROM book_info) +
            (SELECT COUNT(*) FROM class_info) +
            (SELECT COUNT(*) FROM college_info) +
            (SELECT COUNT(*) FROM course_info) +
            (SELECT COUNT(*) FROM dormitory_info) +
            (SELECT COUNT(*) FROM grade_info) +
            (SELECT COUNT(*) FROM lesson_info) +
            (SELECT COUNT(*) FROM major_info) +
            (SELECT COUNT(*) FROM moral_indicator_info) +
            (SELECT COUNT(*) FROM moral_info) +
            (SELECT COUNT(*) FROM permission_info) +
            (SELECT COUNT(*) FROM role_info) +
            (SELECT COUNT(*) FROM role_permission) +
            (SELECT COUNT(*) FROM scholarship_info) +
            (SELECT COUNT(*) FROM status_info) +
            (SELECT COUNT(*) FROM student_info) +
            (SELECT COUNT(*) FROM student_moral_record) +
            (SELECT COUNT(*) FROM teacher_info) +
            (SELECT COUNT(*) FROM tuition_info) +
            (SELECT COUNT(*) FROM user_account)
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

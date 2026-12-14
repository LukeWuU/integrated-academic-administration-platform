-- Student Information Management System
-- Initial data and relationship verification

USE sims;


-- Verify record counts for all tables
WITH record_counts AS (

    SELECT 'college_info' AS table_name,
           COUNT(*) AS actual_count,
           2 AS expected_count
    FROM college_info

    UNION ALL
    SELECT 'major_info', COUNT(*), 2 FROM major_info

    UNION ALL
    SELECT 'class_info', COUNT(*), 2 FROM class_info

    UNION ALL
    SELECT 'dormitory_info', COUNT(*), 2 FROM dormitory_info

    UNION ALL
    SELECT 'student_info', COUNT(*), 4 FROM student_info

    UNION ALL
    SELECT 'teacher_info', COUNT(*), 2 FROM teacher_info

    UNION ALL
    SELECT 'administrator_info', COUNT(*), 1 FROM administrator_info

    UNION ALL
    SELECT 'book_info', COUNT(*), 2 FROM book_info

    UNION ALL
    SELECT 'course_info', COUNT(*), 2 FROM course_info

    UNION ALL
    SELECT 'lesson_info', COUNT(*), 2 FROM lesson_info

    UNION ALL
    SELECT 'grade_info', COUNT(*), 4 FROM grade_info

    UNION ALL
    SELECT 'status_info', COUNT(*), 4 FROM status_info

    UNION ALL
    SELECT 'tuition_info', COUNT(*), 4 FROM tuition_info

    UNION ALL
    SELECT 'scholarship_info', COUNT(*), 2 FROM scholarship_info

    UNION ALL
    SELECT 'moral_info', COUNT(*), 1 FROM moral_info

    UNION ALL
    SELECT 'moral_indicator_info', COUNT(*), 2 FROM moral_indicator_info

    UNION ALL
    SELECT 'student_moral_record', COUNT(*), 8 FROM student_moral_record

    UNION ALL
    SELECT 'role_info', COUNT(*), 3 FROM role_info

    UNION ALL
    SELECT 'permission_info', COUNT(*), 0 FROM permission_info

    UNION ALL
    SELECT 'role_permission', COUNT(*), 0 FROM role_permission

    UNION ALL
    SELECT 'user_account', COUNT(*), 0 FROM user_account
)

SELECT
    table_name,
    actual_count,
    expected_count,
    CASE
        WHEN actual_count = expected_count THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM record_counts

UNION ALL

SELECT
    'TOTAL',
    SUM(actual_count),
    SUM(expected_count),
    CASE
        WHEN SUM(actual_count = expected_count) = COUNT(*)
        THEN 'PASS'
        ELSE 'FAIL'
    END
FROM record_counts;


-- Verify student organizational relationships
SELECT
    s.student_id,
    s.student_name,
    co.college_name,
    m.major_name,
    c.class_name,
    d.dormitory_id
FROM student_info s
JOIN college_info co
    ON s.college_id = co.college_id
JOIN major_info m
    ON s.major_id = m.major_id
    AND s.college_id = m.college_id
JOIN class_info c
    ON s.class_id = c.class_id
    AND s.major_id = c.major_id
    AND s.college_id = c.college_id
JOIN dormitory_info d
    ON s.dormitory_id = d.dormitory_id
ORDER BY s.student_id;


-- Verify academic grade relationships
SELECT
    s.student_id,
    s.student_name,
    c.course_name,
    g.score
FROM grade_info g
JOIN student_info s
    ON g.student_id = s.student_id
JOIN course_info c
    ON g.course_id = c.course_id
ORDER BY s.student_id;


-- Verify enrollment and financial information
SELECT
    s.student_id,
    st.status_state,
    t.amount AS tuition_amount,
    COALESCE(sc.amount, 0) AS scholarship_amount
FROM student_info s
JOIN status_info st
    ON s.student_id = st.student_id
JOIN tuition_info t
    ON s.student_id = t.student_id
LEFT JOIN scholarship_info sc
    ON s.student_id = sc.student_id
ORDER BY s.student_id;


-- Verify moral assessment totals
SELECT
    s.student_id,
    s.student_name,
    r.study_year,
    r.semester,
    SUM(r.score) AS total_score,
    SUM(i.max_score) AS maximum_score
FROM student_moral_record r
JOIN student_info s
    ON r.student_id = s.student_id
JOIN moral_indicator_info i
    ON r.moral_indicator_id = i.moral_indicator_id
GROUP BY
    s.student_id,
    s.student_name,
    r.study_year,
    r.semester
ORDER BY s.student_id;


-- Verify business data consistency
WITH verification_results AS (

    SELECT
        'College Student Counts' AS test_name,
        COUNT(*) = 0 AS passed
    FROM college_info c
    WHERE c.student_count <> (
        SELECT COUNT(*)
        FROM student_info s
        WHERE s.college_id = c.college_id
    )

    UNION ALL

    SELECT 'College Teacher Counts', COUNT(*) = 0
    FROM college_info c
    WHERE c.teacher_count <> (
        SELECT COUNT(*)
        FROM teacher_info t
        WHERE t.college_id = c.college_id
    )

    UNION ALL

    SELECT 'Major Student Counts', COUNT(*) = 0
    FROM major_info m
    WHERE m.student_count <> (
        SELECT COUNT(*)
        FROM student_info s
        WHERE s.major_id = m.major_id
    )

    UNION ALL

    SELECT 'Class Student Counts', COUNT(*) = 0
    FROM class_info c
    WHERE c.student_count <> (
        SELECT COUNT(*)
        FROM student_info s
        WHERE s.class_id = c.class_id
    )

    UNION ALL

    SELECT 'Dormitory Resident Counts', COUNT(*) = 0
    FROM dormitory_info d
    WHERE d.resident_count <> (
        SELECT COUNT(*)
        FROM student_info s
        WHERE s.dormitory_id = d.dormitory_id
    )

    UNION ALL

    SELECT 'Teaching Assignment Counts', COUNT(*) = 0
    FROM lesson_info l
    WHERE l.student_count <> (
        SELECT COUNT(*)
        FROM student_info s
        WHERE s.class_id = l.class_id
    )

    UNION ALL

    SELECT 'Grade Teaching Relationships', COUNT(*) = 0
    FROM grade_info g
    JOIN student_info s
        ON g.student_id = s.student_id
    WHERE NOT EXISTS (
        SELECT 1
        FROM lesson_info l
        WHERE l.course_id = g.course_id
            AND l.class_id = s.class_id
    )

    UNION ALL

    SELECT 'Enrollment Status Coverage', COUNT(*) = 0
    FROM student_info s
    WHERE NOT EXISTS (
        SELECT 1
        FROM status_info st
        WHERE st.student_id = s.student_id
    )

    UNION ALL

    SELECT 'Tuition Record Coverage', COUNT(*) = 0
    FROM student_info s
    WHERE NOT EXISTS (
        SELECT 1
        FROM tuition_info t
        WHERE t.student_id = s.student_id
    )

    UNION ALL

    SELECT 'Moral Score Limits', COUNT(*) = 0
    FROM student_moral_record r
    JOIN moral_indicator_info i
        ON r.moral_indicator_id = i.moral_indicator_id
    WHERE r.score < 0
        OR r.score > i.max_score

    UNION ALL

    SELECT 'Moral Category Maximum Scores', COUNT(*) = 0
    FROM moral_info m
    WHERE m.moral_sum <> (
        SELECT COALESCE(SUM(i.max_score), 0)
        FROM moral_indicator_info i
        WHERE i.moral_id = m.moral_id
    )

    UNION ALL

    SELECT 'Moral Teacher College Consistency', COUNT(*) = 0
    FROM student_moral_record r
    JOIN student_info s
        ON r.student_id = s.student_id
    JOIN teacher_info t
        ON r.teacher_id = t.teacher_id
    WHERE s.college_id <> t.college_id

    UNION ALL

    SELECT 'Initial Application Roles', COUNT(*) = 3
    FROM role_info
    WHERE role_id = account_type
        AND account_type IN (
            'ADMINISTRATOR',
            'TEACHER',
            'STUDENT'
        )

    UNION ALL

    SELECT 'No Default Login Credentials', COUNT(*) = 0
    FROM user_account
)

SELECT
    test_name,
    CASE
        WHEN passed THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM verification_results;


-- Display academic statistics
SELECT
    COUNT(*) AS grade_records,
    MIN(score) AS minimum_score,
    MAX(score) AS maximum_score,
    ROUND(AVG(score), 2) AS average_score,
    SUM(CASE WHEN score >= 60 THEN 1 ELSE 0 END)
        AS passing_students
FROM grade_info;


-- Display financial statistics
SELECT
    (SELECT SUM(amount) FROM tuition_info)
        AS total_tuition,
    (SELECT SUM(amount) FROM scholarship_info)
        AS total_scholarships;


-- Display moral assessment statistics
SELECT
    COUNT(*) AS assessment_records,
    ROUND(AVG(score), 2) AS average_score,
    MIN(score) AS minimum_score,
    MAX(score) AS maximum_score
FROM student_moral_record;

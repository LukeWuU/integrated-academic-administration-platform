-- Student Information Management System
-- Initial demonstration data

USE sims;

START TRANSACTION;


-- College information
INSERT INTO college_info (
    college_id,
    college_name,
    college_type,
    university_name,
    student_count,
    teacher_count,
    college_address,
    remark
) VALUES
(
    'CO001',
    'School of Computer Science',
    'Engineering',
    'Demonstration University',
    2,
    1,
    'Academic Building A',
    'Demonstration college'
),
(
    'CO002',
    'School of Management',
    'Management',
    'Demonstration University',
    2,
    1,
    'Academic Building B',
    'Demonstration college'
);


-- Major information
INSERT INTO major_info (
    major_id,
    major_name,
    major_type,
    college_id,
    student_count,
    remark
) VALUES
(
    'MJ000001',
    'Computer Science and Technology',
    'Engineering',
    'CO001',
    2,
    'Undergraduate program'
),
(
    'MJ000002',
    'Information Management',
    'Management',
    'CO002',
    2,
    'Undergraduate program'
);


-- Class information
INSERT INTO class_info (
    class_id,
    major_id,
    class_name,
    student_count,
    college_id,
    remark
) VALUES
(
    'CL0001',
    'MJ000001',
    'Computer Science Class 2024',
    2,
    'CO001',
    'Demonstration class'
),
(
    'CL0002',
    'MJ000002',
    'Information Management Class 2024',
    2,
    'CO002',
    'Demonstration class'
);


-- Dormitory information
INSERT INTO dormitory_info (
    dormitory_id,
    building_number,
    room_number,
    resident_count,
    dormitory_area,
    dormitory_address,
    remark
) VALUES
(
    'D0001',
    'A',
    '101',
    2,
    24.00,
    'Student Residence A',
    'Demonstration dormitory'
),
(
    'D0002',
    'B',
    '201',
    2,
    24.00,
    'Student Residence B',
    'Demonstration dormitory'
);


-- Teacher information
INSERT INTO teacher_info (
    teacher_id,
    teacher_name,
    teaching_start_date,
    professional_title,
    educational_background,
    department,
    college_id,
    remark
) VALUES
(
    'T20240001',
    'Demo Teacher One',
    '2018-09-01',
    'Associate Professor',
    'Doctorate',
    'Computer Science',
    'CO001',
    'Synthetic teacher record'
),
(
    'T20240002',
    'Demo Teacher Two',
    '2020-09-01',
    'Lecturer',
    'Masters Degree',
    'Information Management',
    'CO002',
    'Synthetic teacher record'
);


-- Student information
INSERT INTO student_info (
    student_id,
    student_name,
    enrollment_date,
    dormitory_id,
    major_id,
    class_id,
    college_id,
    remark
) VALUES
(
    'S20240001',
    'Demo Student One',
    '2024-09-01',
    'D0001',
    'MJ000001',
    'CL0001',
    'CO001',
    'Synthetic student record'
),
(
    'S20240002',
    'Demo Student Two',
    '2024-09-01',
    'D0001',
    'MJ000001',
    'CL0001',
    'CO001',
    'Synthetic student record'
),
(
    'S20240003',
    'Demo Student Three',
    '2024-09-01',
    'D0002',
    'MJ000002',
    'CL0002',
    'CO002',
    'Synthetic student record'
),
(
    'S20240004',
    'Demo Student Four',
    '2024-09-01',
    'D0002',
    'MJ000002',
    'CL0002',
    'CO002',
    'Synthetic student record'
);


-- Administrator information
INSERT INTO administrator_info (
    administrator_id,
    administrator_name,
    remark
) VALUES (
    'A0001',
    'System Administrator',
    'Initial administrator profile'
);


-- Textbook information
INSERT INTO book_info (
    book_id,
    book_name,
    price,
    publish_date,
    publisher,
    publish_edition,
    page_count,
    remark
) VALUES
(
    'B0001',
    'Introduction to Database Systems',
    59.00,
    '2023-01-01',
    'Demonstration Press',
    'First Edition',
    420,
    'Database course textbook'
),
(
    'B0002',
    'Management Information Systems',
    49.00,
    '2023-06-01',
    'Demonstration Press',
    'First Edition',
    360,
    'Management course textbook'
);


-- Course information
INSERT INTO course_info (
    course_id,
    course_name,
    precourse,
    period,
    credit,
    book_id,
    remark
) VALUES
(
    'C0000001',
    'Database Systems',
    'Introduction to Computing',
    64,
    4,
    'B0001',
    'Core academic course'
),
(
    'C0000002',
    'Management Information Systems',
    'Introduction to Management',
    48,
    3,
    'B0002',
    'Core academic course'
);


-- Teaching assignments
INSERT INTO lesson_info (
    teacher_id,
    course_id,
    class_time,
    class_id,
    student_count,
    remark
) VALUES
(
    'T20240001',
    'C0000001',
    '2024-09-02 08:00:00',
    'CL0001',
    2,
    'Initial teaching assignment'
),
(
    'T20240002',
    'C0000002',
    '2024-09-02 10:00:00',
    'CL0002',
    2,
    'Initial teaching assignment'
);


-- Academic grade information
INSERT INTO grade_info (
    student_id,
    course_id,
    score,
    transfer_date,
    remark
) VALUES
(
    'S20240001',
    'C0000001',
    92.00,
    '2025-01-10 09:00:00',
    'Final examination'
),
(
    'S20240002',
    'C0000001',
    85.00,
    '2025-01-10 09:00:00',
    'Final examination'
),
(
    'S20240003',
    'C0000002',
    88.00,
    '2025-01-10 09:00:00',
    'Final examination'
),
(
    'S20240004',
    'C0000002',
    78.00,
    '2025-01-10 09:00:00',
    'Final examination'
);


-- Enrollment status information
INSERT INTO status_info (
    status_id,
    student_id,
    status_state,
    enrollment_date,
    degree,
    remark
) VALUES
(
    'ST0001',
    'S20240001',
    'ENROLLED',
    '2024-09-01',
    'Bachelor',
    'Active enrollment'
),
(
    'ST0002',
    'S20240002',
    'ENROLLED',
    '2024-09-01',
    'Bachelor',
    'Active enrollment'
),
(
    'ST0003',
    'S20240003',
    'ENROLLED',
    '2024-09-01',
    'Bachelor',
    'Active enrollment'
),
(
    'ST0004',
    'S20240004',
    'ENROLLED',
    '2024-09-01',
    'Bachelor',
    'Active enrollment'
);


-- Tuition information
INSERT INTO tuition_info (
    tuition_id,
    student_id,
    amount,
    payment_date,
    remark
) VALUES
(
    'TU0001',
    'S20240001',
    5000.00,
    '2024-09-01',
    'Initial tuition payment'
),
(
    'TU0002',
    'S20240002',
    5000.00,
    '2024-09-01',
    'Initial tuition payment'
),
(
    'TU0003',
    'S20240003',
    4500.00,
    '2024-09-01',
    'Initial tuition payment'
),
(
    'TU0004',
    'S20240004',
    4500.00,
    '2024-09-01',
    'Initial tuition payment'
);


-- Scholarship information
INSERT INTO scholarship_info (
    scholarship_id,
    student_id,
    scholarship_name,
    scholarship_quota,
    amount,
    scholarship_type,
    awarding_organization,
    award_date,
    remark
) VALUES
(
    'SC0001',
    'S20240001',
    'Academic Excellence Scholarship',
    1,
    2000.00,
    'Academic Achievement',
    'Demonstration University',
    '2025-03-01',
    'Demonstration scholarship'
),
(
    'SC0002',
    'S20240003',
    'Academic Achievement Scholarship',
    1,
    1000.00,
    'Academic Achievement',
    'Demonstration University',
    '2025-03-01',
    'Demonstration scholarship'
);


-- Moral assessment categories
INSERT INTO moral_info (
    moral_id,
    moral_type,
    moral_sum,
    remark
) VALUES (
    'M0001',
    'Student Conduct',
    20.00,
    'Demonstration assessment category'
);


-- Moral assessment indicators
INSERT INTO moral_indicator_info (
    moral_indicator_id,
    moral_id,
    moral_name,
    moral_type,
    max_score,
    remark
) VALUES
(
    'MI0001',
    'M0001',
    'Academic Integrity',
    'Academic Conduct',
    10.00,
    'Academic integrity assessment'
),
(
    'MI0002',
    'M0001',
    'Social Responsibility',
    'Personal Conduct',
    10.00,
    'Social responsibility assessment'
);


-- Student moral assessment records
INSERT INTO student_moral_record (
    student_id,
    moral_indicator_id,
    teacher_id,
    study_year,
    semester,
    score,
    score_date,
    remark
) VALUES
('S20240001', 'MI0001', 'T20240001', 1, 1, 9.50, '2025-01-15', 'Semester assessment'),
('S20240001', 'MI0002', 'T20240001', 1, 1, 9.00, '2025-01-15', 'Semester assessment'),
('S20240002', 'MI0001', 'T20240001', 1, 1, 8.50, '2025-01-15', 'Semester assessment'),
('S20240002', 'MI0002', 'T20240001', 1, 1, 8.00, '2025-01-15', 'Semester assessment'),
('S20240003', 'MI0001', 'T20240002', 1, 1, 9.00, '2025-01-15', 'Semester assessment'),
('S20240003', 'MI0002', 'T20240002', 1, 1, 9.50, '2025-01-15', 'Semester assessment'),
('S20240004', 'MI0001', 'T20240002', 1, 1, 8.00, '2025-01-15', 'Semester assessment'),
('S20240004', 'MI0002', 'T20240002', 1, 1, 8.50, '2025-01-15', 'Semester assessment');


-- Initial application roles
INSERT INTO role_info (
    role_id,
    role_name,
    account_type,
    remark
) VALUES
(
    'ADMINISTRATOR',
    'Administrator',
    'ADMINISTRATOR',
    'System administration role'
),
(
    'TEACHER',
    'Teacher',
    'TEACHER',
    'Academic staff role'
),
(
    'STUDENT',
    'Student',
    'STUDENT',
    'Student self-service role'
);


COMMIT;

SELECT 'Initial data insertion completed.' AS initialization_status;

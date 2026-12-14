-- Student Information Management System
-- Course, textbook, teaching, and academic grade tables

USE sims;

-- Textbook information
CREATE TABLE book_info (
    book_id VARCHAR(16) NOT NULL,
    book_name VARCHAR(100) NOT NULL,
    price DECIMAL(10,2),
    publish_date DATE,
    publisher VARCHAR(100),
    publish_edition VARCHAR(100),
    page_count INT UNSIGNED,
    remark VARCHAR(200),

    PRIMARY KEY (book_id),

    CONSTRAINT chk_book_price
        CHECK (price >= 0),

    CONSTRAINT chk_book_page_count
        CHECK (page_count > 0)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Course information
CREATE TABLE course_info (
    course_id VARCHAR(8) NOT NULL,
    course_name VARCHAR(100) NOT NULL,
    precourse VARCHAR(100),
    period INT UNSIGNED NOT NULL,
    credit INT UNSIGNED NOT NULL DEFAULT 0,
    book_id VARCHAR(16),
    remark VARCHAR(200),

    PRIMARY KEY (course_id),

    CONSTRAINT fk_course_book
        FOREIGN KEY (book_id)
        REFERENCES book_info (book_id),

    CONSTRAINT chk_course_period
        CHECK (period > 0)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Teaching assignments
CREATE TABLE lesson_info (
    teacher_id VARCHAR(16) NOT NULL,
    course_id VARCHAR(8) NOT NULL,
    class_time DATETIME NOT NULL,
    class_id VARCHAR(6) NOT NULL,
    student_count INT UNSIGNED NOT NULL DEFAULT 0,
    remark VARCHAR(200),

    PRIMARY KEY (
        teacher_id,
        course_id,
        class_id,
        class_time
    ),

    CONSTRAINT fk_lesson_teacher
        FOREIGN KEY (teacher_id)
        REFERENCES teacher_info (teacher_id),

    CONSTRAINT fk_lesson_course
        FOREIGN KEY (course_id)
        REFERENCES course_info (course_id),

    CONSTRAINT fk_lesson_class
        FOREIGN KEY (class_id)
        REFERENCES class_info (class_id)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Student course enrollment and academic grades
CREATE TABLE grade_info (
    student_id VARCHAR(16) NOT NULL,
    course_id VARCHAR(8) NOT NULL,
    score DECIMAL(5,2),
    transfer_date DATETIME,
    remark VARCHAR(200),

    PRIMARY KEY (
        student_id,
        course_id
    ),

    CONSTRAINT fk_grade_student
        FOREIGN KEY (student_id)
        REFERENCES student_info (student_id),

    CONSTRAINT fk_grade_course
        FOREIGN KEY (course_id)
        REFERENCES course_info (course_id),

    CONSTRAINT chk_grade_score
        CHECK (score BETWEEN 0 AND 100)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Display the current database tables
SHOW TABLES;

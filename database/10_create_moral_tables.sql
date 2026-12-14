-- Student Information Management System
-- Moral assessment categories, indicators, and student records

USE sims;


-- Moral assessment categories
CREATE TABLE moral_info (
    moral_id VARCHAR(12) NOT NULL,
    moral_type VARCHAR(100) NOT NULL,
    moral_sum DECIMAL(5,2) NOT NULL DEFAULT 100.00,
    remark VARCHAR(200),

    PRIMARY KEY (moral_id),

    CONSTRAINT chk_moral_sum
        CHECK (moral_sum > 0 AND moral_sum <= 100)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Moral assessment indicators
CREATE TABLE moral_indicator_info (
    moral_indicator_id VARCHAR(16) NOT NULL,
    moral_id VARCHAR(12) NOT NULL,
    moral_name VARCHAR(100) NOT NULL,
    moral_type VARCHAR(100),
    max_score DECIMAL(5,2) NOT NULL DEFAULT 10.00,
    remark VARCHAR(200),

    PRIMARY KEY (moral_indicator_id),

    CONSTRAINT fk_moral_indicator_category
        FOREIGN KEY (moral_id)
        REFERENCES moral_info (moral_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT chk_moral_indicator_max_score
        CHECK (max_score > 0 AND max_score <= 100)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Student moral assessment records
CREATE TABLE student_moral_record (
    student_id VARCHAR(16) NOT NULL,
    moral_indicator_id VARCHAR(16) NOT NULL,
    teacher_id VARCHAR(16) NOT NULL,
    study_year TINYINT UNSIGNED NOT NULL,
    semester TINYINT UNSIGNED NOT NULL,
    score DECIMAL(5,2) NOT NULL,
    score_date DATE NOT NULL,
    remark VARCHAR(200),

    PRIMARY KEY (
        student_id,
        moral_indicator_id,
        teacher_id,
        study_year,
        semester
    ),

    CONSTRAINT fk_moral_record_student
        FOREIGN KEY (student_id)
        REFERENCES student_info (student_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT fk_moral_record_indicator
        FOREIGN KEY (moral_indicator_id)
        REFERENCES moral_indicator_info (moral_indicator_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT fk_moral_record_teacher
        FOREIGN KEY (teacher_id)
        REFERENCES teacher_info (teacher_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT chk_moral_record_study_year
        CHECK (study_year BETWEEN 1 AND 4),

    CONSTRAINT chk_moral_record_semester
        CHECK (semester IN (1, 2)),

    CONSTRAINT chk_moral_record_score
        CHECK (score BETWEEN 0 AND 100)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Display the current database tables
SHOW TABLES;

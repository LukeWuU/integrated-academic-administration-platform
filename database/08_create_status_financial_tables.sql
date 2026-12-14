-- Student Information Management System
-- Enrollment status, tuition, and scholarship tables

USE sims;


-- Student enrollment status information
CREATE TABLE status_info (
    status_id VARCHAR(16) NOT NULL,
    student_id VARCHAR(16) NOT NULL,
    status_state VARCHAR(50) NOT NULL,
    punishment VARCHAR(100),
    financial_aid VARCHAR(100),
    study_score VARCHAR(100),
    cet_score VARCHAR(100),
    enrollment_date DATE,
    graduation_date DATE,
    degree VARCHAR(100),
    remark VARCHAR(200),

    PRIMARY KEY (status_id),

    UNIQUE KEY uk_status_student (student_id),

    CONSTRAINT fk_status_student
        FOREIGN KEY (student_id)
        REFERENCES student_info (student_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT chk_status_dates
        CHECK (
            graduation_date IS NULL
            OR enrollment_date IS NULL
            OR graduation_date >= enrollment_date
        )

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Student tuition payment information
CREATE TABLE tuition_info (
    tuition_id VARCHAR(16) NOT NULL,
    student_id VARCHAR(16) NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    payment_date DATE NOT NULL,
    remark VARCHAR(200),

    PRIMARY KEY (tuition_id),

    UNIQUE KEY uk_tuition_student (student_id),

    CONSTRAINT fk_tuition_student
        FOREIGN KEY (student_id)
        REFERENCES student_info (student_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT chk_tuition_amount
        CHECK (amount >= 0)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Student scholarship information
CREATE TABLE scholarship_info (
    scholarship_id VARCHAR(16) NOT NULL,
    student_id VARCHAR(16) NOT NULL,
    scholarship_name VARCHAR(50) NOT NULL,
    scholarship_quota INT UNSIGNED,
    amount DECIMAL(10,2) NOT NULL,
    scholarship_type VARCHAR(100),
    awarding_organization VARCHAR(100),
    award_date DATE,
    remark VARCHAR(200),

    PRIMARY KEY (scholarship_id),

    UNIQUE KEY uk_scholarship_student (student_id),

    CONSTRAINT fk_scholarship_student
        FOREIGN KEY (student_id)
        REFERENCES student_info (student_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT chk_scholarship_amount
        CHECK (amount >= 0)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;


-- Display the current database tables
SHOW TABLES;

-- Student Information Management System
-- Foundation tables and organizational relationships

USE sims;

-- College information
CREATE TABLE IF NOT EXISTS college_info (
    college_id VARCHAR(10) NOT NULL,
    college_name VARCHAR(100) NOT NULL,
    college_type VARCHAR(50),
    university_name VARCHAR(100),
    student_count INT UNSIGNED NOT NULL DEFAULT 0,
    teacher_count INT UNSIGNED NOT NULL DEFAULT 0,
    college_address VARCHAR(200),
    remark VARCHAR(200),

    PRIMARY KEY (college_id)
) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- Major information
CREATE TABLE IF NOT EXISTS major_info (
    major_id VARCHAR(8) NOT NULL,
    major_name VARCHAR(100) NOT NULL,
    major_type VARCHAR(50),
    college_id VARCHAR(10) NOT NULL,
    student_count INT UNSIGNED NOT NULL DEFAULT 0,
    remark VARCHAR(200),

    PRIMARY KEY (major_id),

    UNIQUE KEY uk_major_college (
        major_id,
        college_id
    ),

    CONSTRAINT fk_major_college
        FOREIGN KEY (college_id)
        REFERENCES college_info (college_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT
) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- Class information
CREATE TABLE IF NOT EXISTS class_info (
    class_id VARCHAR(6) NOT NULL,
    major_id VARCHAR(8) NOT NULL,
    class_name VARCHAR(100) NOT NULL,
    student_count INT UNSIGNED NOT NULL DEFAULT 0,
    college_id VARCHAR(10) NOT NULL,
    remark VARCHAR(200),

    PRIMARY KEY (class_id),

    CONSTRAINT fk_class_major_college
        FOREIGN KEY (major_id, college_id)
        REFERENCES major_info (major_id, college_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT fk_class_college
        FOREIGN KEY (college_id)
        REFERENCES college_info (college_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT
) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- Dormitory information
CREATE TABLE IF NOT EXISTS dormitory_info (
    dormitory_id VARCHAR(5) NOT NULL,
    building_number VARCHAR(20) NOT NULL,
    room_number VARCHAR(20) NOT NULL,
    resident_count INT UNSIGNED NOT NULL DEFAULT 0,
    dormitory_area DECIMAL(8,2),
    dormitory_address VARCHAR(200),
    remark VARCHAR(200),

    PRIMARY KEY (dormitory_id),

    UNIQUE KEY uk_dormitory_room (
        building_number,
        room_number
    ),

    CONSTRAINT chk_dormitory_area
        CHECK (dormitory_area > 0)
) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- Display the initialized tables
SHOW TABLES;

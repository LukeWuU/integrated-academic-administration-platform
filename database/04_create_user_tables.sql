-- Student Information Management System
-- User information and access control tables

USE sims;

-- Ensure consistent class, major, and college relationships
ALTER TABLE class_info
    ADD UNIQUE KEY uk_class_major_college (
        class_id,
        major_id,
        college_id
    );

-- Student information
CREATE TABLE student_info (
    student_id VARCHAR(16) NOT NULL,
    student_name VARCHAR(50) NOT NULL,
    age INT UNSIGNED,
    card_id VARCHAR(18),
    telephone VARCHAR(11),
    birthday DATE,
    source VARCHAR(100),
    enrollment_date DATE,
    address VARCHAR(100),
    dormitory_id VARCHAR(5),
    major_id VARCHAR(8) NOT NULL,
    class_id VARCHAR(6) NOT NULL,
    college_id VARCHAR(10) NOT NULL,
    remark VARCHAR(200),

    PRIMARY KEY (student_id),

    CONSTRAINT fk_student_dormitory
        FOREIGN KEY (dormitory_id)
        REFERENCES dormitory_info (dormitory_id),

    CONSTRAINT fk_student_major
        FOREIGN KEY (major_id, college_id)
        REFERENCES major_info (major_id, college_id),

    CONSTRAINT fk_student_class
        FOREIGN KEY (class_id, major_id, college_id)
        REFERENCES class_info (class_id, major_id, college_id),

    CONSTRAINT fk_student_college
        FOREIGN KEY (college_id)
        REFERENCES college_info (college_id)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- Teacher information
CREATE TABLE teacher_info (
    teacher_id VARCHAR(16) NOT NULL,
    teacher_name VARCHAR(50) NOT NULL,
    age INT UNSIGNED,
    card_id VARCHAR(18),
    telephone VARCHAR(11),
    birthday DATE,
    teaching_start_date DATE,
    professional_title VARCHAR(100),
    educational_background VARCHAR(100),
    department VARCHAR(100),
    college_id VARCHAR(10) NOT NULL,
    remark VARCHAR(200),

    PRIMARY KEY (teacher_id),

    CONSTRAINT fk_teacher_college
        FOREIGN KEY (college_id)
        REFERENCES college_info (college_id)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- Administrator information
CREATE TABLE administrator_info (
    administrator_id VARCHAR(16) NOT NULL,
    administrator_name VARCHAR(50) NOT NULL,
    telephone VARCHAR(11),
    remark VARCHAR(200),

    PRIMARY KEY (administrator_id)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- User role information
CREATE TABLE role_info (
    role_id VARCHAR(32) NOT NULL,
    role_name VARCHAR(50) NOT NULL,
    account_type VARCHAR(16) NOT NULL,
    remark VARCHAR(200),

    PRIMARY KEY (role_id),

    UNIQUE KEY uk_role_account_type (
        role_id,
        account_type
    ),

    CONSTRAINT chk_role_account_type
        CHECK (
            account_type IN (
                'STUDENT',
                'TEACHER',
                'ADMINISTRATOR'
            )
        )

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- System permission information
CREATE TABLE permission_info (
    permission_id VARCHAR(64) NOT NULL,
    permission_name VARCHAR(100) NOT NULL,
    remark VARCHAR(200),

    PRIMARY KEY (permission_id)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- Role and permission relationships
CREATE TABLE role_permission (
    role_id VARCHAR(32) NOT NULL,
    permission_id VARCHAR(64) NOT NULL,

    PRIMARY KEY (
        role_id,
        permission_id
    ),

    CONSTRAINT fk_role_permission_role
        FOREIGN KEY (role_id)
        REFERENCES role_info (role_id),

    CONSTRAINT fk_role_permission_permission
        FOREIGN KEY (permission_id)
        REFERENCES permission_info (permission_id)

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- User authentication accounts
CREATE TABLE user_account (
    account_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL,
    password_hash VARCHAR(255)
        CHARACTER SET ascii
        COLLATE ascii_bin
        NOT NULL,
    role_id VARCHAR(32) NOT NULL,
    account_type VARCHAR(16) NOT NULL,
    student_id VARCHAR(16),
    teacher_id VARCHAR(16),
    administrator_id VARCHAR(16),
    enabled TINYINT UNSIGNED NOT NULL DEFAULT 1,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (account_id),

    UNIQUE KEY uk_account_username (username),
    UNIQUE KEY uk_account_student (student_id),
    UNIQUE KEY uk_account_teacher (teacher_id),
    UNIQUE KEY uk_account_administrator (administrator_id),

    CONSTRAINT fk_account_role
        FOREIGN KEY (role_id, account_type)
        REFERENCES role_info (role_id, account_type),

    CONSTRAINT fk_account_student
        FOREIGN KEY (student_id)
        REFERENCES student_info (student_id),

    CONSTRAINT fk_account_teacher
        FOREIGN KEY (teacher_id)
        REFERENCES teacher_info (teacher_id),

    CONSTRAINT fk_account_administrator
        FOREIGN KEY (administrator_id)
        REFERENCES administrator_info (administrator_id),

    CONSTRAINT chk_account_enabled
        CHECK (enabled IN (0, 1)),

    CONSTRAINT chk_account_owner
        CHECK (
            (
                account_type = 'STUDENT'
                AND student_id IS NOT NULL
                AND teacher_id IS NULL
                AND administrator_id IS NULL
            )
            OR
            (
                account_type = 'TEACHER'
                AND student_id IS NULL
                AND teacher_id IS NOT NULL
                AND administrator_id IS NULL
            )
            OR
            (
                account_type = 'ADMINISTRATOR'
                AND student_id IS NULL
                AND teacher_id IS NULL
                AND administrator_id IS NOT NULL
            )
        )

) ENGINE=InnoDB
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

-- Display the current database tables
SHOW TABLES;

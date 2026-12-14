USE sims;
CREATE TABLE IF NOT EXISTS course_selection (
    student_id VARCHAR(16) NOT NULL,
    course_id VARCHAR(8) NOT NULL,
    selected_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (student_id, course_id),
    KEY ix_selection_course (course_id),
    CONSTRAINT fk_selection_student FOREIGN KEY (student_id) REFERENCES student_info(student_id),
    CONSTRAINT fk_selection_course FOREIGN KEY (course_id) REFERENCES course_info(course_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS dormitory_rating (
    dormitory_id VARCHAR(5) NOT NULL,
    rating_month DATE NOT NULL,
    score DECIMAL(5,2) NOT NULL,
    remark VARCHAR(200) NOT NULL,
    PRIMARY KEY (dormitory_id, rating_month),
    CONSTRAINT fk_rating_dormitory FOREIGN KEY (dormitory_id) REFERENCES dormitory_info(dormitory_id),
    CONSTRAINT chk_rating_month CHECK (DAYOFMONTH(rating_month)=1),
    CONSTRAINT chk_dormitory_score CHECK (score BETWEEN 0 AND 100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS dormitory_request (
    request_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    request_type VARCHAR(12) NOT NULL,
    request_state VARCHAR(20) NOT NULL,
    student_id VARCHAR(16) NOT NULL,
    dormitory_id VARCHAR(5) NOT NULL,
    other_student_id VARCHAR(16) DEFAULT NULL,
    other_dormitory_id VARCHAR(5) DEFAULT NULL,
    rating_month DATE DEFAULT NULL,
    reason VARCHAR(200) NOT NULL,
    decision VARCHAR(200) DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    consent_at DATETIME DEFAULT NULL,
    decided_at DATETIME DEFAULT NULL,
    decided_by BIGINT UNSIGNED DEFAULT NULL,
    UNIQUE KEY uk_dormitory_month_request (dormitory_id, rating_month),
    CONSTRAINT fk_dorm_request_student FOREIGN KEY (student_id) REFERENCES student_info(student_id),
    CONSTRAINT fk_dorm_request_other FOREIGN KEY (other_student_id) REFERENCES student_info(student_id),
    CONSTRAINT fk_dorm_request_room FOREIGN KEY (dormitory_id) REFERENCES dormitory_info(dormitory_id),
    CONSTRAINT fk_dorm_request_other_room FOREIGN KEY (other_dormitory_id) REFERENCES dormitory_info(dormitory_id),
    CONSTRAINT fk_dorm_request_rating FOREIGN KEY (dormitory_id,rating_month) REFERENCES dormitory_rating(dormitory_id,rating_month),
    CONSTRAINT chk_dorm_request_type CHECK ((request_type='EXCELLENCE' AND rating_month IS NOT NULL AND other_student_id IS NULL AND other_dormitory_id IS NULL) OR (request_type='SWAP' AND rating_month IS NULL AND other_student_id IS NOT NULL AND other_dormitory_id IS NOT NULL AND student_id<>other_student_id AND dormitory_id<>other_dormitory_id)),
    CONSTRAINT chk_dorm_request_state CHECK (request_state IN ('WAITING_CONSENT','PENDING','APPROVED','REJECTED') AND (request_type='SWAP' OR request_state<>'WAITING_CONSENT'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

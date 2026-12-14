USE sims;
CREATE TABLE IF NOT EXISTS grade_request (
 request_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
 student_id VARCHAR(16) NOT NULL, course_id VARCHAR(8) NOT NULL,
 request_type ENUM('CORRECTION','REVIEW') NOT NULL,
 request_state ENUM('PENDING','APPROVED','REJECTED','ASSIGNED','RESOLVED') NOT NULL DEFAULT 'PENDING',
 requester_id BIGINT UNSIGNED NOT NULL,
 old_score DECIMAL(5,2), proposed_score DECIMAL(5,2), old_transfer_date DATETIME,
 reason VARCHAR(200) NOT NULL, decision VARCHAR(200), reviewer_id VARCHAR(16),
 assigned_by BIGINT UNSIGNED, decided_by BIGINT UNSIGNED,
 review_result VARCHAR(200), review_score DECIMAL(5,2),
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, decided_at DATETIME,
 INDEX ix_grade_request_grade (student_id, course_id, request_state),
 CONSTRAINT chk_request_proposed CHECK (proposed_score BETWEEN 0 AND 100),
 CONSTRAINT chk_request_review CHECK (review_score BETWEEN 0 AND 100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

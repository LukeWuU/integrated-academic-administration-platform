-- Academic record archive marker; apply this migration once to the existing schema.
ALTER TABLE status_info ADD COLUMN archived_at DATETIME DEFAULT NULL;

CREATE TABLE IF NOT EXISTS status_history (
    history_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    status_id VARCHAR(16) NOT NULL,
    old_state VARCHAR(50) NOT NULL,
    new_state VARCHAR(50) NOT NULL,
    reason VARCHAR(200) NOT NULL,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    changed_by BIGINT UNSIGNED NOT NULL,
    CONSTRAINT fk_history_status FOREIGN KEY(status_id) REFERENCES status_info(status_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE IF NOT EXISTS status_event (
    event_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    status_id VARCHAR(16) NOT NULL,
    event_type VARCHAR(12) NOT NULL,
    event_date DATE NOT NULL,
    description VARCHAR(200) NOT NULL,
    CONSTRAINT fk_event_status FOREIGN KEY(status_id) REFERENCES status_info(status_id),
    CONSTRAINT chk_status_event_type CHECK(event_type IN ('REWARD','PUNISHMENT'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE IF NOT EXISTS graduation_destination (
    status_id VARCHAR(16) PRIMARY KEY,
    destination_type VARCHAR(20) NOT NULL,
    destination_name VARCHAR(200) DEFAULT NULL,
    recorded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_destination_status FOREIGN KEY(status_id) REFERENCES status_info(status_id),
    CONSTRAINT chk_destination_type CHECK(destination_type IN ('EMPLOYED','FURTHER_STUDY','SEEKING','OTHER','UNKNOWN'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE IF NOT EXISTS scholarship_request (
    request_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id VARCHAR(16) NOT NULL,
    scholarship_name VARCHAR(50) NOT NULL,
    reason VARCHAR(200) NOT NULL,
    request_state VARCHAR(12) NOT NULL DEFAULT 'PENDING',
    review_note VARCHAR(200) DEFAULT NULL,
    reviewed_at DATETIME DEFAULT NULL,
    reviewed_by BIGINT UNSIGNED DEFAULT NULL,
    decision VARCHAR(200) DEFAULT NULL,
    scholarship_id VARCHAR(16) DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    decided_at DATETIME DEFAULT NULL,
    decided_by BIGINT UNSIGNED DEFAULT NULL,
    CONSTRAINT fk_sch_request_student FOREIGN KEY(student_id) REFERENCES student_info(student_id),
    CONSTRAINT fk_sch_request_award FOREIGN KEY(scholarship_id) REFERENCES scholarship_info(scholarship_id),
    CONSTRAINT chk_sch_request_state CHECK(request_state IN ('PENDING','REVIEWED','APPROVED','REJECTED') AND ((request_state='APPROVED' AND scholarship_id IS NOT NULL) OR (request_state<>'APPROVED' AND scholarship_id IS NULL)))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
START TRANSACTION;
INSERT INTO permission_info(permission_id,permission_name) VALUES('status.read.assigned','status read assigned') ON DUPLICATE KEY UPDATE permission_name='status read assigned';
INSERT INTO role_permission(role_id,permission_id) VALUES('TEACHER','status.read.assigned') ON DUPLICATE KEY UPDATE role_id='TEACHER';
COMMIT;

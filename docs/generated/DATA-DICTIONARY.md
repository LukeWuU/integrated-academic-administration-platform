# Database data dictionary and role catalog

Generated from live schema metadata. No business data rows or credential values are included. Default values are omitted; see reviewed DDL for complete definitions.

## tables

| TABLE_NAME | ENGINE | TABLE_COLLATION |
| --- | --- | --- |
| administrator_info | InnoDB | utf8mb4_0900_ai_ci |
| book_info | InnoDB | utf8mb4_0900_ai_ci |
| class_info | InnoDB | utf8mb4_0900_ai_ci |
| college_info | InnoDB | utf8mb4_0900_ai_ci |
| course_info | InnoDB | utf8mb4_0900_ai_ci |
| course_selection | InnoDB | utf8mb4_0900_ai_ci |
| dormitory_info | InnoDB | utf8mb4_0900_ai_ci |
| dormitory_rating | InnoDB | utf8mb4_0900_ai_ci |
| dormitory_request | InnoDB | utf8mb4_0900_ai_ci |
| grade_info | InnoDB | utf8mb4_0900_ai_ci |
| grade_request | InnoDB | utf8mb4_0900_ai_ci |
| graduation_destination | InnoDB | utf8mb4_0900_ai_ci |
| lesson_info | InnoDB | utf8mb4_0900_ai_ci |
| major_info | InnoDB | utf8mb4_0900_ai_ci |
| moral_indicator_info | InnoDB | utf8mb4_0900_ai_ci |
| moral_info | InnoDB | utf8mb4_0900_ai_ci |
| permission_info | InnoDB | utf8mb4_0900_ai_ci |
| role_info | InnoDB | utf8mb4_0900_ai_ci |
| role_permission | InnoDB | utf8mb4_0900_ai_ci |
| scholarship_info | InnoDB | utf8mb4_0900_ai_ci |
| scholarship_request | InnoDB | utf8mb4_0900_ai_ci |
| status_event | InnoDB | utf8mb4_0900_ai_ci |
| status_history | InnoDB | utf8mb4_0900_ai_ci |
| status_info | InnoDB | utf8mb4_0900_ai_ci |
| student_info | InnoDB | utf8mb4_0900_ai_ci |
| student_moral_record | InnoDB | utf8mb4_0900_ai_ci |
| teacher_info | InnoDB | utf8mb4_0900_ai_ci |
| tuition_info | InnoDB | utf8mb4_0900_ai_ci |
| user_account | InnoDB | utf8mb4_0900_ai_ci |

## columns

| TABLE_NAME | ORDINAL_POSITION | COLUMN_NAME | COLUMN_TYPE | IS_NULLABLE | COLUMN_KEY | EXTRA |
| --- | --- | --- | --- | --- | --- | --- |
| administrator_info | 1 | administrator_id | varchar(16) | NO | PRI |  |
| administrator_info | 2 | administrator_name | varchar(50) | NO |  |  |
| administrator_info | 3 | telephone | varchar(11) | YES |  |  |
| administrator_info | 4 | remark | varchar(200) | YES |  |  |
| book_info | 1 | book_id | varchar(16) | NO | PRI |  |
| book_info | 2 | book_name | varchar(100) | NO |  |  |
| book_info | 3 | price | decimal(10,2) | YES |  |  |
| book_info | 4 | publish_date | date | YES |  |  |
| book_info | 5 | publisher | varchar(100) | YES |  |  |
| book_info | 6 | publish_edition | varchar(100) | YES |  |  |
| book_info | 7 | page_count | int unsigned | YES |  |  |
| book_info | 8 | remark | varchar(200) | YES |  |  |
| class_info | 1 | class_id | varchar(6) | NO | PRI |  |
| class_info | 2 | major_id | varchar(8) | NO | MUL |  |
| class_info | 3 | class_name | varchar(100) | NO |  |  |
| class_info | 4 | student_count | int unsigned | NO |  |  |
| class_info | 5 | college_id | varchar(10) | NO | MUL |  |
| class_info | 6 | remark | varchar(200) | YES |  |  |
| college_info | 1 | college_id | varchar(10) | NO | PRI |  |
| college_info | 2 | college_name | varchar(100) | NO |  |  |
| college_info | 3 | college_type | varchar(50) | YES |  |  |
| college_info | 4 | university_name | varchar(100) | YES |  |  |
| college_info | 5 | student_count | int unsigned | NO |  |  |
| college_info | 6 | teacher_count | int unsigned | NO |  |  |
| college_info | 7 | college_address | varchar(200) | YES |  |  |
| college_info | 8 | remark | varchar(200) | YES |  |  |
| course_info | 1 | course_id | varchar(8) | NO | PRI |  |
| course_info | 2 | course_name | varchar(100) | NO |  |  |
| course_info | 3 | precourse | varchar(100) | YES |  |  |
| course_info | 4 | period | int unsigned | NO |  |  |
| course_info | 5 | credit | int unsigned | NO |  |  |
| course_info | 6 | book_id | varchar(16) | YES | MUL |  |
| course_info | 7 | remark | varchar(200) | YES |  |  |
| course_selection | 1 | student_id | varchar(16) | NO | PRI |  |
| course_selection | 2 | course_id | varchar(8) | NO | PRI |  |
| course_selection | 3 | selected_at | datetime | NO |  | DEFAULT_GENERATED |
| dormitory_info | 1 | dormitory_id | varchar(5) | NO | PRI |  |
| dormitory_info | 2 | building_number | varchar(20) | NO | MUL |  |
| dormitory_info | 3 | room_number | varchar(20) | NO |  |  |
| dormitory_info | 4 | resident_count | int unsigned | NO |  |  |
| dormitory_info | 5 | dormitory_area | decimal(8,2) | YES |  |  |
| dormitory_info | 6 | dormitory_address | varchar(200) | YES |  |  |
| dormitory_info | 7 | remark | varchar(200) | YES |  |  |
| dormitory_rating | 1 | dormitory_id | varchar(5) | NO | PRI |  |
| dormitory_rating | 2 | rating_month | date | NO | PRI |  |
| dormitory_rating | 3 | score | decimal(5,2) | NO |  |  |
| dormitory_rating | 4 | remark | varchar(200) | NO |  |  |
| dormitory_request | 1 | request_id | bigint unsigned | NO | PRI | auto_increment |
| dormitory_request | 2 | request_type | varchar(12) | NO |  |  |
| dormitory_request | 3 | request_state | varchar(20) | NO |  |  |
| dormitory_request | 4 | student_id | varchar(16) | NO | MUL |  |
| dormitory_request | 5 | dormitory_id | varchar(5) | NO | MUL |  |
| dormitory_request | 6 | other_student_id | varchar(16) | YES | MUL |  |
| dormitory_request | 7 | other_dormitory_id | varchar(5) | YES | MUL |  |
| dormitory_request | 8 | rating_month | date | YES |  |  |
| dormitory_request | 9 | reason | varchar(200) | NO |  |  |
| dormitory_request | 10 | decision | varchar(200) | YES |  |  |
| dormitory_request | 11 | created_at | datetime | NO |  | DEFAULT_GENERATED |
| dormitory_request | 12 | consent_at | datetime | YES |  |  |
| dormitory_request | 13 | decided_at | datetime | YES |  |  |
| dormitory_request | 14 | decided_by | bigint unsigned | YES |  |  |
| grade_info | 1 | student_id | varchar(16) | NO | PRI |  |
| grade_info | 2 | course_id | varchar(8) | NO | PRI |  |
| grade_info | 3 | score | decimal(5,2) | YES |  |  |
| grade_info | 4 | transfer_date | datetime | YES |  |  |
| grade_info | 5 | remark | varchar(200) | YES |  |  |
| grade_request | 1 | request_id | bigint unsigned | NO | PRI | auto_increment |
| grade_request | 2 | student_id | varchar(16) | NO | MUL |  |
| grade_request | 3 | course_id | varchar(8) | NO |  |  |
| grade_request | 4 | request_type | enum('CORRECTION','REVIEW') | NO |  |  |
| grade_request | 5 | request_state | enum('PENDING','APPROVED','REJECTED','ASSIGNED','RESOLVED') | NO |  |  |
| grade_request | 6 | requester_id | bigint unsigned | NO |  |  |
| grade_request | 7 | old_score | decimal(5,2) | YES |  |  |
| grade_request | 8 | proposed_score | decimal(5,2) | YES |  |  |
| grade_request | 9 | old_transfer_date | datetime | YES |  |  |
| grade_request | 10 | reason | varchar(200) | NO |  |  |
| grade_request | 11 | decision | varchar(200) | YES |  |  |
| grade_request | 12 | reviewer_id | varchar(16) | YES |  |  |
| grade_request | 13 | assigned_by | bigint unsigned | YES |  |  |
| grade_request | 14 | decided_by | bigint unsigned | YES |  |  |
| grade_request | 15 | review_result | varchar(200) | YES |  |  |
| grade_request | 16 | review_score | decimal(5,2) | YES |  |  |
| grade_request | 17 | created_at | datetime | NO |  | DEFAULT_GENERATED |
| grade_request | 18 | decided_at | datetime | YES |  |  |
| graduation_destination | 1 | status_id | varchar(16) | NO | PRI |  |
| graduation_destination | 2 | destination_type | varchar(20) | NO |  |  |
| graduation_destination | 3 | destination_name | varchar(200) | YES |  |  |
| graduation_destination | 4 | recorded_at | datetime | NO |  | DEFAULT_GENERATED |
| lesson_info | 1 | teacher_id | varchar(16) | NO | PRI |  |
| lesson_info | 2 | course_id | varchar(8) | NO | PRI |  |
| lesson_info | 3 | class_time | datetime | NO | PRI |  |
| lesson_info | 4 | class_id | varchar(6) | NO | PRI |  |
| lesson_info | 5 | student_count | int unsigned | NO |  |  |
| lesson_info | 6 | remark | varchar(200) | YES |  |  |
| major_info | 1 | major_id | varchar(8) | NO | PRI |  |
| major_info | 2 | major_name | varchar(100) | NO |  |  |
| major_info | 3 | major_type | varchar(50) | YES |  |  |
| major_info | 4 | college_id | varchar(10) | NO | MUL |  |
| major_info | 5 | student_count | int unsigned | NO |  |  |
| major_info | 6 | remark | varchar(200) | YES |  |  |
| moral_indicator_info | 1 | moral_indicator_id | varchar(16) | NO | PRI |  |
| moral_indicator_info | 2 | moral_id | varchar(12) | NO | MUL |  |
| moral_indicator_info | 3 | moral_name | varchar(100) | NO |  |  |
| moral_indicator_info | 4 | moral_type | varchar(100) | YES |  |  |
| moral_indicator_info | 5 | max_score | decimal(5,2) | NO |  |  |
| moral_indicator_info | 6 | remark | varchar(200) | YES |  |  |
| moral_info | 1 | moral_id | varchar(12) | NO | PRI |  |
| moral_info | 2 | moral_type | varchar(100) | NO |  |  |
| moral_info | 3 | moral_sum | decimal(5,2) | NO |  |  |
| moral_info | 4 | remark | varchar(200) | YES |  |  |
| permission_info | 1 | permission_id | varchar(64) | NO | PRI |  |
| permission_info | 2 | permission_name | varchar(100) | NO |  |  |
| permission_info | 3 | remark | varchar(200) | YES |  |  |
| role_info | 1 | role_id | varchar(32) | NO | PRI |  |
| role_info | 2 | role_name | varchar(50) | NO |  |  |
| role_info | 3 | account_type | varchar(16) | NO |  |  |
| role_info | 4 | remark | varchar(200) | YES |  |  |
| role_permission | 1 | role_id | varchar(32) | NO | PRI |  |
| role_permission | 2 | permission_id | varchar(64) | NO | PRI |  |
| scholarship_info | 1 | scholarship_id | varchar(16) | NO | PRI |  |
| scholarship_info | 2 | student_id | varchar(16) | NO | UNI |  |
| scholarship_info | 3 | scholarship_name | varchar(50) | NO |  |  |
| scholarship_info | 4 | scholarship_quota | int unsigned | YES |  |  |
| scholarship_info | 5 | amount | decimal(10,2) | NO |  |  |
| scholarship_info | 6 | scholarship_type | varchar(100) | YES |  |  |
| scholarship_info | 7 | awarding_organization | varchar(100) | YES |  |  |
| scholarship_info | 8 | award_date | date | YES |  |  |
| scholarship_info | 9 | remark | varchar(200) | YES |  |  |
| scholarship_request | 1 | request_id | bigint unsigned | NO | PRI | auto_increment |
| scholarship_request | 2 | student_id | varchar(16) | NO | MUL |  |
| scholarship_request | 3 | scholarship_name | varchar(50) | NO |  |  |
| scholarship_request | 4 | reason | varchar(200) | NO |  |  |
| scholarship_request | 5 | request_state | varchar(12) | NO |  |  |
| scholarship_request | 6 | review_note | varchar(200) | YES |  |  |
| scholarship_request | 7 | reviewed_at | datetime | YES |  |  |
| scholarship_request | 8 | reviewed_by | bigint unsigned | YES |  |  |
| scholarship_request | 9 | decision | varchar(200) | YES |  |  |
| scholarship_request | 10 | scholarship_id | varchar(16) | YES | MUL |  |
| scholarship_request | 11 | created_at | datetime | NO |  | DEFAULT_GENERATED |
| scholarship_request | 12 | decided_at | datetime | YES |  |  |
| scholarship_request | 13 | decided_by | bigint unsigned | YES |  |  |
| status_event | 1 | event_id | bigint unsigned | NO | PRI | auto_increment |
| status_event | 2 | status_id | varchar(16) | NO | MUL |  |
| status_event | 3 | event_type | varchar(12) | NO |  |  |
| status_event | 4 | event_date | date | NO |  |  |
| status_event | 5 | description | varchar(200) | NO |  |  |
| status_history | 1 | history_id | bigint unsigned | NO | PRI | auto_increment |
| status_history | 2 | status_id | varchar(16) | NO | MUL |  |
| status_history | 3 | old_state | varchar(50) | NO |  |  |
| status_history | 4 | new_state | varchar(50) | NO |  |  |
| status_history | 5 | reason | varchar(200) | NO |  |  |
| status_history | 6 | changed_at | datetime | NO |  | DEFAULT_GENERATED |
| status_history | 7 | changed_by | bigint unsigned | NO |  |  |
| status_info | 1 | status_id | varchar(16) | NO | PRI |  |
| status_info | 2 | student_id | varchar(16) | NO | UNI |  |
| status_info | 3 | status_state | varchar(50) | NO |  |  |
| status_info | 4 | punishment | varchar(100) | YES |  |  |
| status_info | 5 | financial_aid | varchar(100) | YES |  |  |
| status_info | 6 | study_score | varchar(100) | YES |  |  |
| status_info | 7 | cet_score | varchar(100) | YES |  |  |
| status_info | 8 | enrollment_date | date | YES |  |  |
| status_info | 9 | graduation_date | date | YES |  |  |
| status_info | 10 | degree | varchar(100) | YES |  |  |
| status_info | 11 | remark | varchar(200) | YES |  |  |
| status_info | 12 | archived_at | datetime | YES |  |  |
| student_info | 1 | student_id | varchar(16) | NO | PRI |  |
| student_info | 2 | student_name | varchar(50) | NO |  |  |
| student_info | 3 | age | int unsigned | YES |  |  |
| student_info | 4 | card_id | varchar(18) | YES |  |  |
| student_info | 5 | telephone | varchar(11) | YES |  |  |
| student_info | 6 | birthday | date | YES |  |  |
| student_info | 7 | source | varchar(100) | YES |  |  |
| student_info | 8 | enrollment_date | date | YES |  |  |
| student_info | 9 | address | varchar(100) | YES |  |  |
| student_info | 10 | dormitory_id | varchar(5) | YES | MUL |  |
| student_info | 11 | major_id | varchar(8) | NO | MUL |  |
| student_info | 12 | class_id | varchar(6) | NO | MUL |  |
| student_info | 13 | college_id | varchar(10) | NO | MUL |  |
| student_info | 14 | remark | varchar(200) | YES |  |  |
| student_moral_record | 1 | student_id | varchar(16) | NO | PRI |  |
| student_moral_record | 2 | moral_indicator_id | varchar(16) | NO | PRI |  |
| student_moral_record | 3 | teacher_id | varchar(16) | NO | PRI |  |
| student_moral_record | 4 | study_year | tinyint unsigned | NO | PRI |  |
| student_moral_record | 5 | semester | tinyint unsigned | NO | PRI |  |
| student_moral_record | 6 | score | decimal(5,2) | NO |  |  |
| student_moral_record | 7 | score_date | date | NO |  |  |
| student_moral_record | 8 | remark | varchar(200) | YES |  |  |
| teacher_info | 1 | teacher_id | varchar(16) | NO | PRI |  |
| teacher_info | 2 | teacher_name | varchar(50) | NO |  |  |
| teacher_info | 3 | age | int unsigned | YES |  |  |
| teacher_info | 4 | card_id | varchar(18) | YES |  |  |
| teacher_info | 5 | telephone | varchar(11) | YES |  |  |
| teacher_info | 6 | birthday | date | YES |  |  |
| teacher_info | 7 | teaching_start_date | date | YES |  |  |
| teacher_info | 8 | professional_title | varchar(100) | YES |  |  |
| teacher_info | 9 | educational_background | varchar(100) | YES |  |  |
| teacher_info | 10 | department | varchar(100) | YES |  |  |
| teacher_info | 11 | college_id | varchar(10) | NO | MUL |  |
| teacher_info | 12 | remark | varchar(200) | YES |  |  |
| tuition_info | 1 | tuition_id | varchar(16) | NO | PRI |  |
| tuition_info | 2 | student_id | varchar(16) | NO | UNI |  |
| tuition_info | 3 | amount | decimal(10,2) | NO |  |  |
| tuition_info | 4 | payment_date | date | NO |  |  |
| tuition_info | 5 | remark | varchar(200) | YES |  |  |
| user_account | 1 | account_id | bigint unsigned | NO | PRI | auto_increment |
| user_account | 2 | username | varchar(50) | NO | UNI |  |
| user_account | 3 | password_hash | varchar(255) | NO |  |  |
| user_account | 4 | role_id | varchar(32) | NO | MUL |  |
| user_account | 5 | account_type | varchar(16) | NO |  |  |
| user_account | 6 | student_id | varchar(16) | YES | UNI |  |
| user_account | 7 | teacher_id | varchar(16) | YES | UNI |  |
| user_account | 8 | administrator_id | varchar(16) | YES | UNI |  |
| user_account | 9 | enabled | tinyint unsigned | NO |  |  |
| user_account | 10 | created_at | timestamp | NO |  | DEFAULT_GENERATED |

## keys

| TABLE_NAME | CONSTRAINT_NAME | ORDINAL_POSITION | COLUMN_NAME | REFERENCED_TABLE_NAME | REFERENCED_COLUMN_NAME |
| --- | --- | --- | --- | --- | --- |
| administrator_info | PRIMARY | 1 | administrator_id | NULL | NULL |
| book_info | PRIMARY | 1 | book_id | NULL | NULL |
| class_info | fk_class_college | 1 | college_id | college_info | college_id |
| class_info | fk_class_major_college | 1 | major_id | major_info | major_id |
| class_info | fk_class_major_college | 2 | college_id | major_info | college_id |
| class_info | PRIMARY | 1 | class_id | NULL | NULL |
| class_info | uk_class_major_college | 1 | class_id | NULL | NULL |
| class_info | uk_class_major_college | 2 | major_id | NULL | NULL |
| class_info | uk_class_major_college | 3 | college_id | NULL | NULL |
| college_info | PRIMARY | 1 | college_id | NULL | NULL |
| course_info | fk_course_book | 1 | book_id | book_info | book_id |
| course_info | PRIMARY | 1 | course_id | NULL | NULL |
| course_selection | fk_selection_course | 1 | course_id | course_info | course_id |
| course_selection | fk_selection_student | 1 | student_id | student_info | student_id |
| course_selection | PRIMARY | 1 | student_id | NULL | NULL |
| course_selection | PRIMARY | 2 | course_id | NULL | NULL |
| dormitory_info | PRIMARY | 1 | dormitory_id | NULL | NULL |
| dormitory_info | uk_dormitory_room | 1 | building_number | NULL | NULL |
| dormitory_info | uk_dormitory_room | 2 | room_number | NULL | NULL |
| dormitory_rating | fk_rating_dormitory | 1 | dormitory_id | dormitory_info | dormitory_id |
| dormitory_rating | PRIMARY | 1 | dormitory_id | NULL | NULL |
| dormitory_rating | PRIMARY | 2 | rating_month | NULL | NULL |
| dormitory_request | fk_dorm_request_other | 1 | other_student_id | student_info | student_id |
| dormitory_request | fk_dorm_request_other_room | 1 | other_dormitory_id | dormitory_info | dormitory_id |
| dormitory_request | fk_dorm_request_rating | 1 | dormitory_id | dormitory_rating | dormitory_id |
| dormitory_request | fk_dorm_request_rating | 2 | rating_month | dormitory_rating | rating_month |
| dormitory_request | fk_dorm_request_room | 1 | dormitory_id | dormitory_info | dormitory_id |
| dormitory_request | fk_dorm_request_student | 1 | student_id | student_info | student_id |
| dormitory_request | PRIMARY | 1 | request_id | NULL | NULL |
| dormitory_request | uk_dormitory_month_request | 1 | dormitory_id | NULL | NULL |
| dormitory_request | uk_dormitory_month_request | 2 | rating_month | NULL | NULL |
| grade_info | fk_grade_course | 1 | course_id | course_info | course_id |
| grade_info | fk_grade_student | 1 | student_id | student_info | student_id |
| grade_info | PRIMARY | 1 | student_id | NULL | NULL |
| grade_info | PRIMARY | 2 | course_id | NULL | NULL |
| grade_request | PRIMARY | 1 | request_id | NULL | NULL |
| graduation_destination | fk_destination_status | 1 | status_id | status_info | status_id |
| graduation_destination | PRIMARY | 1 | status_id | NULL | NULL |
| lesson_info | fk_lesson_class | 1 | class_id | class_info | class_id |
| lesson_info | fk_lesson_course | 1 | course_id | course_info | course_id |
| lesson_info | fk_lesson_teacher | 1 | teacher_id | teacher_info | teacher_id |
| lesson_info | PRIMARY | 1 | teacher_id | NULL | NULL |
| lesson_info | PRIMARY | 2 | course_id | NULL | NULL |
| lesson_info | PRIMARY | 3 | class_id | NULL | NULL |
| lesson_info | PRIMARY | 4 | class_time | NULL | NULL |
| major_info | fk_major_college | 1 | college_id | college_info | college_id |
| major_info | PRIMARY | 1 | major_id | NULL | NULL |
| major_info | uk_major_college | 1 | major_id | NULL | NULL |
| major_info | uk_major_college | 2 | college_id | NULL | NULL |
| moral_indicator_info | fk_moral_indicator_category | 1 | moral_id | moral_info | moral_id |
| moral_indicator_info | PRIMARY | 1 | moral_indicator_id | NULL | NULL |
| moral_info | PRIMARY | 1 | moral_id | NULL | NULL |
| permission_info | PRIMARY | 1 | permission_id | NULL | NULL |
| role_info | PRIMARY | 1 | role_id | NULL | NULL |
| role_info | uk_role_account_type | 1 | role_id | NULL | NULL |
| role_info | uk_role_account_type | 2 | account_type | NULL | NULL |
| role_permission | fk_role_permission_permission | 1 | permission_id | permission_info | permission_id |
| role_permission | fk_role_permission_role | 1 | role_id | role_info | role_id |
| role_permission | PRIMARY | 1 | role_id | NULL | NULL |
| role_permission | PRIMARY | 2 | permission_id | NULL | NULL |
| scholarship_info | fk_scholarship_student | 1 | student_id | student_info | student_id |
| scholarship_info | PRIMARY | 1 | scholarship_id | NULL | NULL |
| scholarship_info | uk_scholarship_student | 1 | student_id | NULL | NULL |
| scholarship_request | fk_sch_request_award | 1 | scholarship_id | scholarship_info | scholarship_id |
| scholarship_request | fk_sch_request_student | 1 | student_id | student_info | student_id |
| scholarship_request | PRIMARY | 1 | request_id | NULL | NULL |
| status_event | fk_event_status | 1 | status_id | status_info | status_id |
| status_event | PRIMARY | 1 | event_id | NULL | NULL |
| status_history | fk_history_status | 1 | status_id | status_info | status_id |
| status_history | PRIMARY | 1 | history_id | NULL | NULL |
| status_info | fk_status_student | 1 | student_id | student_info | student_id |
| status_info | PRIMARY | 1 | status_id | NULL | NULL |
| status_info | uk_status_student | 1 | student_id | NULL | NULL |
| student_info | fk_student_class | 1 | class_id | class_info | class_id |
| student_info | fk_student_class | 2 | major_id | class_info | major_id |
| student_info | fk_student_class | 3 | college_id | class_info | college_id |
| student_info | fk_student_college | 1 | college_id | college_info | college_id |
| student_info | fk_student_dormitory | 1 | dormitory_id | dormitory_info | dormitory_id |
| student_info | fk_student_major | 1 | major_id | major_info | major_id |
| student_info | fk_student_major | 2 | college_id | major_info | college_id |
| student_info | PRIMARY | 1 | student_id | NULL | NULL |
| student_moral_record | fk_moral_record_indicator | 1 | moral_indicator_id | moral_indicator_info | moral_indicator_id |
| student_moral_record | fk_moral_record_student | 1 | student_id | student_info | student_id |
| student_moral_record | fk_moral_record_teacher | 1 | teacher_id | teacher_info | teacher_id |
| student_moral_record | PRIMARY | 1 | student_id | NULL | NULL |
| student_moral_record | PRIMARY | 2 | moral_indicator_id | NULL | NULL |
| student_moral_record | PRIMARY | 3 | teacher_id | NULL | NULL |
| student_moral_record | PRIMARY | 4 | study_year | NULL | NULL |
| student_moral_record | PRIMARY | 5 | semester | NULL | NULL |
| teacher_info | fk_teacher_college | 1 | college_id | college_info | college_id |
| teacher_info | PRIMARY | 1 | teacher_id | NULL | NULL |
| tuition_info | fk_tuition_student | 1 | student_id | student_info | student_id |
| tuition_info | PRIMARY | 1 | tuition_id | NULL | NULL |
| tuition_info | uk_tuition_student | 1 | student_id | NULL | NULL |
| user_account | fk_account_administrator | 1 | administrator_id | administrator_info | administrator_id |
| user_account | fk_account_role | 1 | role_id | role_info | role_id |
| user_account | fk_account_role | 2 | account_type | role_info | account_type |
| user_account | fk_account_student | 1 | student_id | student_info | student_id |
| user_account | fk_account_teacher | 1 | teacher_id | teacher_info | teacher_id |
| user_account | PRIMARY | 1 | account_id | NULL | NULL |
| user_account | uk_account_administrator | 1 | administrator_id | NULL | NULL |
| user_account | uk_account_student | 1 | student_id | NULL | NULL |
| user_account | uk_account_teacher | 1 | teacher_id | NULL | NULL |
| user_account | uk_account_username | 1 | username | NULL | NULL |

## indexes

| TABLE_NAME | INDEX_NAME | NON_UNIQUE | SEQ_IN_INDEX | COLUMN_NAME | SUB_PART | INDEX_TYPE |
| --- | --- | --- | --- | --- | --- | --- |
| administrator_info | PRIMARY | 0 | 1 | administrator_id | NULL | BTREE |
| book_info | PRIMARY | 0 | 1 | book_id | NULL | BTREE |
| class_info | fk_class_college | 1 | 1 | college_id | NULL | BTREE |
| class_info | fk_class_major_college | 1 | 1 | major_id | NULL | BTREE |
| class_info | fk_class_major_college | 1 | 2 | college_id | NULL | BTREE |
| class_info | PRIMARY | 0 | 1 | class_id | NULL | BTREE |
| class_info | uk_class_major_college | 0 | 1 | class_id | NULL | BTREE |
| class_info | uk_class_major_college | 0 | 2 | major_id | NULL | BTREE |
| class_info | uk_class_major_college | 0 | 3 | college_id | NULL | BTREE |
| college_info | PRIMARY | 0 | 1 | college_id | NULL | BTREE |
| course_info | fk_course_book | 1 | 1 | book_id | NULL | BTREE |
| course_info | PRIMARY | 0 | 1 | course_id | NULL | BTREE |
| course_selection | ix_selection_course | 1 | 1 | course_id | NULL | BTREE |
| course_selection | PRIMARY | 0 | 1 | student_id | NULL | BTREE |
| course_selection | PRIMARY | 0 | 2 | course_id | NULL | BTREE |
| dormitory_info | PRIMARY | 0 | 1 | dormitory_id | NULL | BTREE |
| dormitory_info | uk_dormitory_room | 0 | 1 | building_number | NULL | BTREE |
| dormitory_info | uk_dormitory_room | 0 | 2 | room_number | NULL | BTREE |
| dormitory_rating | PRIMARY | 0 | 1 | dormitory_id | NULL | BTREE |
| dormitory_rating | PRIMARY | 0 | 2 | rating_month | NULL | BTREE |
| dormitory_request | fk_dorm_request_other | 1 | 1 | other_student_id | NULL | BTREE |
| dormitory_request | fk_dorm_request_other_room | 1 | 1 | other_dormitory_id | NULL | BTREE |
| dormitory_request | fk_dorm_request_student | 1 | 1 | student_id | NULL | BTREE |
| dormitory_request | PRIMARY | 0 | 1 | request_id | NULL | BTREE |
| dormitory_request | uk_dormitory_month_request | 0 | 1 | dormitory_id | NULL | BTREE |
| dormitory_request | uk_dormitory_month_request | 0 | 2 | rating_month | NULL | BTREE |
| grade_info | fk_grade_course | 1 | 1 | course_id | NULL | BTREE |
| grade_info | PRIMARY | 0 | 1 | student_id | NULL | BTREE |
| grade_info | PRIMARY | 0 | 2 | course_id | NULL | BTREE |
| grade_request | ix_grade_request_grade | 1 | 1 | student_id | NULL | BTREE |
| grade_request | ix_grade_request_grade | 1 | 2 | course_id | NULL | BTREE |
| grade_request | ix_grade_request_grade | 1 | 3 | request_state | NULL | BTREE |
| grade_request | PRIMARY | 0 | 1 | request_id | NULL | BTREE |
| graduation_destination | PRIMARY | 0 | 1 | status_id | NULL | BTREE |
| lesson_info | fk_lesson_class | 1 | 1 | class_id | NULL | BTREE |
| lesson_info | fk_lesson_course | 1 | 1 | course_id | NULL | BTREE |
| lesson_info | PRIMARY | 0 | 1 | teacher_id | NULL | BTREE |
| lesson_info | PRIMARY | 0 | 2 | course_id | NULL | BTREE |
| lesson_info | PRIMARY | 0 | 3 | class_id | NULL | BTREE |
| lesson_info | PRIMARY | 0 | 4 | class_time | NULL | BTREE |
| major_info | fk_major_college | 1 | 1 | college_id | NULL | BTREE |
| major_info | PRIMARY | 0 | 1 | major_id | NULL | BTREE |
| major_info | uk_major_college | 0 | 1 | major_id | NULL | BTREE |
| major_info | uk_major_college | 0 | 2 | college_id | NULL | BTREE |
| moral_indicator_info | fk_moral_indicator_category | 1 | 1 | moral_id | NULL | BTREE |
| moral_indicator_info | PRIMARY | 0 | 1 | moral_indicator_id | NULL | BTREE |
| moral_info | PRIMARY | 0 | 1 | moral_id | NULL | BTREE |
| permission_info | PRIMARY | 0 | 1 | permission_id | NULL | BTREE |
| role_info | PRIMARY | 0 | 1 | role_id | NULL | BTREE |
| role_info | uk_role_account_type | 0 | 1 | role_id | NULL | BTREE |
| role_info | uk_role_account_type | 0 | 2 | account_type | NULL | BTREE |
| role_permission | fk_role_permission_permission | 1 | 1 | permission_id | NULL | BTREE |
| role_permission | PRIMARY | 0 | 1 | role_id | NULL | BTREE |
| role_permission | PRIMARY | 0 | 2 | permission_id | NULL | BTREE |
| scholarship_info | PRIMARY | 0 | 1 | scholarship_id | NULL | BTREE |
| scholarship_info | uk_scholarship_student | 0 | 1 | student_id | NULL | BTREE |
| scholarship_request | fk_sch_request_award | 1 | 1 | scholarship_id | NULL | BTREE |
| scholarship_request | fk_sch_request_student | 1 | 1 | student_id | NULL | BTREE |
| scholarship_request | PRIMARY | 0 | 1 | request_id | NULL | BTREE |
| status_event | fk_event_status | 1 | 1 | status_id | NULL | BTREE |
| status_event | PRIMARY | 0 | 1 | event_id | NULL | BTREE |
| status_history | fk_history_status | 1 | 1 | status_id | NULL | BTREE |
| status_history | PRIMARY | 0 | 1 | history_id | NULL | BTREE |
| status_info | PRIMARY | 0 | 1 | status_id | NULL | BTREE |
| status_info | uk_status_student | 0 | 1 | student_id | NULL | BTREE |
| student_info | fk_student_class | 1 | 1 | class_id | NULL | BTREE |
| student_info | fk_student_class | 1 | 2 | major_id | NULL | BTREE |
| student_info | fk_student_class | 1 | 3 | college_id | NULL | BTREE |
| student_info | fk_student_college | 1 | 1 | college_id | NULL | BTREE |
| student_info | fk_student_dormitory | 1 | 1 | dormitory_id | NULL | BTREE |
| student_info | fk_student_major | 1 | 1 | major_id | NULL | BTREE |
| student_info | fk_student_major | 1 | 2 | college_id | NULL | BTREE |
| student_info | PRIMARY | 0 | 1 | student_id | NULL | BTREE |
| student_moral_record | fk_moral_record_indicator | 1 | 1 | moral_indicator_id | NULL | BTREE |
| student_moral_record | fk_moral_record_teacher | 1 | 1 | teacher_id | NULL | BTREE |
| student_moral_record | PRIMARY | 0 | 1 | student_id | NULL | BTREE |
| student_moral_record | PRIMARY | 0 | 2 | moral_indicator_id | NULL | BTREE |
| student_moral_record | PRIMARY | 0 | 3 | teacher_id | NULL | BTREE |
| student_moral_record | PRIMARY | 0 | 4 | study_year | NULL | BTREE |
| student_moral_record | PRIMARY | 0 | 5 | semester | NULL | BTREE |
| teacher_info | fk_teacher_college | 1 | 1 | college_id | NULL | BTREE |
| teacher_info | PRIMARY | 0 | 1 | teacher_id | NULL | BTREE |
| tuition_info | PRIMARY | 0 | 1 | tuition_id | NULL | BTREE |
| tuition_info | uk_tuition_student | 0 | 1 | student_id | NULL | BTREE |
| user_account | fk_account_role | 1 | 1 | role_id | NULL | BTREE |
| user_account | fk_account_role | 1 | 2 | account_type | NULL | BTREE |
| user_account | PRIMARY | 0 | 1 | account_id | NULL | BTREE |
| user_account | uk_account_administrator | 0 | 1 | administrator_id | NULL | BTREE |
| user_account | uk_account_student | 0 | 1 | student_id | NULL | BTREE |
| user_account | uk_account_teacher | 0 | 1 | teacher_id | NULL | BTREE |
| user_account | uk_account_username | 0 | 1 | username | NULL | BTREE |

## foreign-key-rules

| TABLE_NAME | CONSTRAINT_NAME | REFERENCED_TABLE_NAME | UPDATE_RULE | DELETE_RULE |
| --- | --- | --- | --- | --- |
| class_info | fk_class_college | college_info | RESTRICT | RESTRICT |
| class_info | fk_class_major_college | major_info | RESTRICT | RESTRICT |
| course_info | fk_course_book | book_info | NO ACTION | NO ACTION |
| course_selection | fk_selection_course | course_info | NO ACTION | NO ACTION |
| course_selection | fk_selection_student | student_info | NO ACTION | NO ACTION |
| dormitory_rating | fk_rating_dormitory | dormitory_info | NO ACTION | NO ACTION |
| dormitory_request | fk_dorm_request_other | student_info | NO ACTION | NO ACTION |
| dormitory_request | fk_dorm_request_other_room | dormitory_info | NO ACTION | NO ACTION |
| dormitory_request | fk_dorm_request_rating | dormitory_rating | NO ACTION | NO ACTION |
| dormitory_request | fk_dorm_request_room | dormitory_info | NO ACTION | NO ACTION |
| dormitory_request | fk_dorm_request_student | student_info | NO ACTION | NO ACTION |
| grade_info | fk_grade_course | course_info | NO ACTION | NO ACTION |
| grade_info | fk_grade_student | student_info | NO ACTION | NO ACTION |
| graduation_destination | fk_destination_status | status_info | NO ACTION | NO ACTION |
| lesson_info | fk_lesson_class | class_info | NO ACTION | NO ACTION |
| lesson_info | fk_lesson_course | course_info | NO ACTION | NO ACTION |
| lesson_info | fk_lesson_teacher | teacher_info | NO ACTION | NO ACTION |
| major_info | fk_major_college | college_info | RESTRICT | RESTRICT |
| moral_indicator_info | fk_moral_indicator_category | moral_info | RESTRICT | RESTRICT |
| role_permission | fk_role_permission_permission | permission_info | NO ACTION | NO ACTION |
| role_permission | fk_role_permission_role | role_info | NO ACTION | NO ACTION |
| scholarship_info | fk_scholarship_student | student_info | RESTRICT | RESTRICT |
| scholarship_request | fk_sch_request_award | scholarship_info | NO ACTION | NO ACTION |
| scholarship_request | fk_sch_request_student | student_info | NO ACTION | NO ACTION |
| status_event | fk_event_status | status_info | NO ACTION | NO ACTION |
| status_history | fk_history_status | status_info | NO ACTION | NO ACTION |
| status_info | fk_status_student | student_info | RESTRICT | RESTRICT |
| student_info | fk_student_class | class_info | NO ACTION | NO ACTION |
| student_info | fk_student_college | college_info | NO ACTION | NO ACTION |
| student_info | fk_student_dormitory | dormitory_info | NO ACTION | NO ACTION |
| student_info | fk_student_major | major_info | NO ACTION | NO ACTION |
| student_moral_record | fk_moral_record_indicator | moral_indicator_info | RESTRICT | RESTRICT |
| student_moral_record | fk_moral_record_student | student_info | RESTRICT | RESTRICT |
| student_moral_record | fk_moral_record_teacher | teacher_info | RESTRICT | RESTRICT |
| teacher_info | fk_teacher_college | college_info | NO ACTION | NO ACTION |
| tuition_info | fk_tuition_student | student_info | RESTRICT | RESTRICT |
| user_account | fk_account_administrator | administrator_info | NO ACTION | NO ACTION |
| user_account | fk_account_role | role_info | NO ACTION | NO ACTION |
| user_account | fk_account_student | student_info | NO ACTION | NO ACTION |
| user_account | fk_account_teacher | teacher_info | NO ACTION | NO ACTION |

## checks

| TABLE_NAME | CONSTRAINT_NAME | CHECK_CLAUSE |
| --- | --- | --- |
| book_info | chk_book_page_count | (`page_count` &gt; 0) |
| book_info | chk_book_price | (`price` &gt;= 0) |
| course_info | chk_course_period | (`period` &gt; 0) |
| dormitory_info | chk_dormitory_area | (`dormitory_area` &gt; 0) |
| dormitory_rating | chk_dormitory_score | (`score` between 0 and 100) |
| dormitory_rating | chk_rating_month | (dayofmonth(`rating_month`) = 1) |
| dormitory_request | chk_dorm_request_state | ((`request_state` in (_utf8mb4\\'WAITING_CONSENT\\',_utf8mb4\\'PENDING\\',_utf8mb4\\'APPROVED\\',_utf8mb4\\'REJECTED\\')) and ((`request_type` = _utf8mb4\\'SWAP\\') or (`request_state` &lt;&gt; _utf8mb4\\'WAITING_CONSENT\\'))) |
| dormitory_request | chk_dorm_request_type | (((`request_type` = _utf8mb4\\'EXCELLENCE\\') and (`rating_month` is not null) and (`other_student_id` is null) and (`other_dormitory_id` is null)) or ((`request_type` = _utf8mb4\\'SWAP\\') and (`rating_month` is null) and (`other_student_id` is not null) and (`other_dormitory_id` is not null) and (`student_id` &lt;&gt; `other_student_id`) and (`dormitory_id` &lt;&gt; `other_dormitory_id`))) |
| grade_info | chk_grade_score | (`score` between 0 and 100) |
| grade_request | chk_request_proposed | (`proposed_score` between 0 and 100) |
| grade_request | chk_request_review | (`review_score` between 0 and 100) |
| graduation_destination | chk_destination_type | (`destination_type` in (_utf8mb4\\'EMPLOYED\\',_utf8mb4\\'FURTHER_STUDY\\',_utf8mb4\\'SEEKING\\',_utf8mb4\\'OTHER\\',_utf8mb4\\'UNKNOWN\\')) |
| moral_indicator_info | chk_moral_indicator_max_score | ((`max_score` &gt; 0) and (`max_score` &lt;= 100)) |
| moral_info | chk_moral_sum | ((`moral_sum` &gt; 0) and (`moral_sum` &lt;= 100)) |
| role_info | chk_role_account_type | (`account_type` in (_utf8mb4\\'STUDENT\\',_utf8mb4\\'TEACHER\\',_utf8mb4\\'ADMINISTRATOR\\')) |
| scholarship_info | chk_scholarship_amount | (`amount` &gt;= 0) |
| scholarship_request | chk_sch_request_state | ((`request_state` in (_utf8mb4\\'PENDING\\',_utf8mb4\\'REVIEWED\\',_utf8mb4\\'APPROVED\\',_utf8mb4\\'REJECTED\\')) and (((`request_state` = _utf8mb4\\'APPROVED\\') and (`scholarship_id` is not null)) or ((`request_state` &lt;&gt; _utf8mb4\\'APPROVED\\') and (`scholarship_id` is null)))) |
| status_event | chk_status_event_type | (`event_type` in (_utf8mb4\\'REWARD\\',_utf8mb4\\'PUNISHMENT\\')) |
| status_info | chk_status_dates | ((`graduation_date` is null) or (`enrollment_date` is null) or (`graduation_date` &gt;= `enrollment_date`)) |
| student_moral_record | chk_moral_record_score | (`score` between 0 and 100) |
| student_moral_record | chk_moral_record_semester | (`semester` in (1,2)) |
| student_moral_record | chk_moral_record_study_year | (`study_year` between 1 and 4) |
| tuition_info | chk_tuition_amount | (`amount` &gt;= 0) |
| user_account | chk_account_enabled | (`enabled` in (0,1)) |
| user_account | chk_account_owner | (((`account_type` = _utf8mb4\\'STUDENT\\') and (`student_id` is not null) and (`teacher_id` is null) and (`administrator_id` is null)) or ((`account_type` = _utf8mb4\\'TEACHER\\') and (`student_id` is null) and (`teacher_id` is not null) and (`administrator_id` is null)) or ((`account_type` = _utf8mb4\\'ADMINISTRATOR\\') and (`student_id` is null) and (`teacher_id` is null) and (`administrator_id` is not null))) |

## role-permissions

| role_id | permission_id |
| --- | --- |
| ADMINISTRATOR | course.manage |
| ADMINISTRATOR | finance.manage |
| ADMINISTRATOR | grade.manage |
| ADMINISTRATOR | moral.manage |
| ADMINISTRATOR | organization.manage |
| ADMINISTRATOR | password.change.self |
| ADMINISTRATOR | profile.read.self |
| ADMINISTRATOR | status.manage |
| ADMINISTRATOR | student.manage |
| ADMINISTRATOR | system.manage |
| ADMINISTRATOR | teacher.manage |
| STUDENT | course.read.self |
| STUDENT | finance.read.self |
| STUDENT | grade.read.self |
| STUDENT | moral.read.self |
| STUDENT | password.change.self |
| STUDENT | profile.read.self |
| STUDENT | status.read.self |
| STUDENT | student.read.self |
| TEACHER | course.read.assigned |
| TEACHER | grade.read.assigned |
| TEACHER | grade.write.assigned |
| TEACHER | moral.read.college |
| TEACHER | moral.write.college |
| TEACHER | password.change.self |
| TEACHER | profile.read.self |
| TEACHER | status.read.assigned |
| TEACHER | student.read.assigned |

## permissions

| permission_id | permission_name |
| --- | --- |
| course.manage | course manage |
| course.read.assigned | course read assigned |
| course.read.self | course read self |
| finance.manage | finance manage |
| finance.read.self | finance read self |
| grade.manage | grade manage |
| grade.read.assigned | grade read assigned |
| grade.read.self | grade read self |
| grade.write.assigned | grade write assigned |
| moral.manage | moral manage |
| moral.read.college | moral read college |
| moral.read.self | moral read self |
| moral.write.college | moral write college |
| organization.manage | organization manage |
| password.change.self | password change self |
| profile.read.self | profile read self |
| status.manage | status manage |
| status.read.assigned | status read assigned |
| status.read.self | status read self |
| student.manage | student manage |
| student.read.assigned | student read assigned |
| student.read.self | student read self |
| system.manage | system manage |
| teacher.manage | teacher manage |

## roles

| role_id | role_name | account_type |
| --- | --- | --- |
| ADMINISTRATOR | Administrator | ADMINISTRATOR |
| STUDENT | Student | STUDENT |
| TEACHER | Teacher | TEACHER |

# Database documentation

The authoritative schema is the local MySQL `sims` database and the reviewed SQL source under `database/`. The accepted baseline contains 29 base tables. The following is a logical domain summary, not a replacement for DDL.

| Domain | Confirmed tables |
|---|---|
| Identity and access | `user_account`, `role_info`, `permission_info`, `role_permission` |
| Organization | `college_info`, `major_info`, `class_info`, `teacher_info`, `student_info` |
| Housing | `dormitory_info`, `dormitory_rating`, `dormitory_request` |
| Curriculum | `book_info`, `course_info`, `lesson_info`, `course_selection` |
| Assessment | `grade_info`, `grade_request` |
| Academic status and finance | `status_info`, `status_history`, `status_event`, `graduation_destination`, `scholarship_info`, `scholarship_request`, `tuition_info` |
| Moral education | `moral_info`, `moral_indicator_info`, `student_moral_record` |

The 28 names above were confirmed in the final count queries; the remaining table must be identified from live metadata rather than guessed. Student organization links include college, major, class and dormitory. Course records may link to textbooks. Teaching assignments connect teachers, courses and classes. Grade and selection records are separate. User accounts are maintained separately from profiles. Exact column types, keys, indexes and check expressions come from metadata, not these descriptions.

## Generate the exact dictionary

Run `scripts/export-release-metadata.ps1` from the initialized local machine. It exports only metadata (tables, columns without default values, key columns, indexes, check expressions, roles/permission IDs) into a new directory under `%LOCALAPPDATA%\SIMS\Reports`. It does not export student rows, account passwords, identity numbers or financial data. Review metadata and the migration inventory before copying approved documentation to `docs/generated/`.

The later migrations observed in the delivery archives are `05-grade-requests.sql`, `06-course-selection.sql`, `08-dormitory-requests.sql`, `09-academic-status.sql` and `10-moral-education.sql`. Earlier initialization scripts and any additional local changes must be identified from the actual checkout. Apply migrations once and only after checking their prerequisites. MySQL DDL can commit independently; do not assume a failed migration rolled back.

## Backup and recovery

Use `scripts/test-backup-restore.ps1` with the existing administrator credential only on the synthetic local environment. Subset 12 verified logical restoration in an isolated temporary schema, with table definitions and ordered data matching. Never restore over the original database as a test. Backups contain private data and credential hashes; keep them outside Git and restrict access. Server configuration, grants, binary logs and disaster recovery are separate from this logical schema backup.

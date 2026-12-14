# Moral education

## Assessment catalogs

Install `10-moral-education.sql` once, after backing up the source and database. It adds category M0002 with ten ten-point indicators. No table or permission changes are required. Category M0001 and its eight historical scores remain unchanged. Run the SQL in a noninteractive MySQL session without `--force`, so an error terminates the connection and rolls back the pending transaction.

Administrators may create and edit unused categories and indicators. The maximum points of an indicator represent its relative weight. The allocated indicator points may not exceed the category maximum and must equal that maximum before any score is saved. A category with scores is locked against catalog changes. A revised assessment requires a new category. An empty, unused, non-default category can be deleted. Teachers can enter or update their own scores for students in their college and with teaching assignments in the selected period. Batch scoring applies one score to a single indicator for up to 50 students, atomically. Students may see only their own assessment. All changes require a valid session and CSRF token.

## Results

Each category is evaluated independently. A teacher's score is the sum of the indicator points divided by the category maximum and multiplied by 100. All expected teachers must have completed all indicators before a semester result is displayed. An annual result requires two complete semesters; a four-year result requires four complete annual results. Means are rounded to two decimal places at each level. A missing score is not zero. For an existing score, the historical scorer is also included in the expected teacher set. The current teaching roster is inferred from `lesson_info.class_time`, the student's enrollment year, current class and college, with September 1 and February 1 term boundaries. This is not a historical enrollment or teacher-assignment snapshot; changes to assignments can affect completeness. Historical scores outside an indicator's maximum are treated as incomplete.

The Academic Status scholarship section displays completed M0002 semester scores to authorized administrators and the student. It does not automatically decide awards or change scholarship records. A new category is not automatically substituted for M0002 in this reference.

## Validation

Build with `mvn clean package`. Run `java -cp "target/test-classes;target/classes" com.sims.service.MoralPolicyCheck` (34 checks). Stop the normal server, then run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\run-automated-web-tests.ps1" -Suite Moral` (71 planned checks), followed by the runner without a suite argument. The integration suite uses only the original synthetic baseline, temporary catalog IDs, and a unique test marker. It removes its temporary data in a finally block and compares the three original moral tables. Do not run it against a real student database. The isolated server uses a temporary WAR, not a production verification-code bypass. Keep the repaired status integration script from the preceding module; it is not replaced by this package.

## Operational limits

The score maximum and catalog locking rules are enforced by the application and its transactions, not by new database triggers. Privileged direct SQL writes must preserve these invariants. The system does not store an audit trail for score corrections or versioned teaching rosters. No independent concurrency, production-scale, or four-year end-to-end benchmark has been run. Assessment is advisory and requires institutional review before real-world use.

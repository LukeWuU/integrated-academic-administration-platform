# Grade request schema

Apply `05-grade-requests.sql` once using a database administrator account. The application account needs only the existing SELECT, INSERT, UPDATE and DELETE privileges on the `sims` database. Do not grant schema modification privileges to the application account.

The request table preserves historical identifiers and scores independently of the current grade record. A grade with an active correction or review cannot be deleted through the application. Resolved or rejected requests remain available as history even after a grade is removed. Do not use real student data in the integration fixtures.

The original grade key remains (student_id, course_id). The entry timestamp is preserved when a score is corrected. Academic term filters use the original entry timestamp as a proxy for the term; they do not implement separate course attempts or authoritative term registration.

# User guide

Use the current image verification code on the login page. Application accounts are distinct from the MySQL account. Password changes use the current password and confirmation, with the existing policy requiring 15–128 characters. A successful password change signs the user out. If a demonstration password changes, its local saved credential must also be updated securely; do not rerun account initialization on an existing database. Always log out when finished.

| Feature | Administrator | Teacher | Student |
|---|---|---|---|
| Accounts and roles | Manage authorized accounts and roles | No management access | No management access |
| Student information | Search and manage profiles | Assigned students only | Own profile |
| Grades | Enter, import, delete and review requests within policy | Assigned teaching scope; entry and correction requests | Own grades and review requests |
| Courses | Courses, textbooks, teaching assignments and selections | Assigned course scope | Own eligible course scope and selections |
| Classes | Management and searches within permissions | Authorized classes | Own class scope |
| Dormitories | Management and requests within permissions | Authorized scope | Own information and applicable requests |
| Academic status | Authorized records, history, events, finance and applications | Assigned records, no private finance | Own authorized records and applications |
| Moral education | Management and authorized indicators | College-scoped operations as permitted | Own assessment |

This is the built-in role summary. Customized role assignments can narrow access; server-side permission checks and record scopes are authoritative. The metadata export provides the exact current role-to-permission mapping. In the accepted demonstration, there are three roles, 24 permission identifiers and 28 mappings.

For grade import, download the application's XLSX template; the demonstrated implementation supports up to 200 rows and rejects invalid batches instead of overwriting existing grades. Teacher correction requests use the seven-day policy. Academic Status has a dedicated print layout; general pages do not have equivalent print formatting. HTTP 403 indicates access denied; HTTP 404 may deliberately conceal unauthorized records. Do not try to access records outside the authorized scope.

# Integrated Academic Administration Platform

The Integrated Academic Administration Platform is a Java web application for academic administration. It provides role-based access for administrators, teachers and students to manage or view student profiles, grades, courses, textbooks, classes, dormitories, academic status, tuition, scholarships and moral education records. The repository is intended for development and evaluation with synthetic data.

## Demonstration release and verification

**[Download v1.0.1-demo](https://github.com/LukeWuU/integrated-academic-administration-platform/releases/tag/v1.0.1-demo)** - published demonstration pre-release.

The published package is pinned to source commit `6a77505be331b396214f44da207858aa7d052dab`. The final packaged WAR passed all 824 system assurance checks and all 17 local HTTPS checks (841/841, zero failures). All four release assets were uploaded and their GitHub-reported SHA-256 digests match the local package records. The previous public Release and its tag have been removed. The original experimental source remains accessible at [commit 7a36554](https://github.com/LukeWuU/integrated-academic-administration-platform/commit/7a36554c8f3d4bbd1eccec83cf4f40cf907f533e) for research traceability. Documentation updates on `main` do not change the tagged source or released WAR. See [release notes](docs/RELEASE-NOTES-v1.0.1-demo.md) and [release guide](docs/RELEASE.md).

For compatibility, the Maven artifact ID, WAR filename, local Tomcat context path, Java package namespace, database schema and local credential identifiers retain their existing values. These identifiers are independent of the GitHub repository name.

### Key features

| Area | Capabilities |
|---|---|
| Authentication and administration | CAPTCHA, session management, role-based access, accounts and permissions |
| Academic records | Student profiles, grades, Excel grade import, courses, textbooks and classes |
| Student services | Dormitory management, academic status, tuition and scholarships |
| Moral education | Assessment records and role-specific workflows |
| System assurance | Database integrity, regression checks, backup/restore and local HTTPS demonstration |

### Verification results

| Verification | Result |
|---|---:|
| Java policy checks | 234/234 passed |
| Web integration checks (including 49 interface checks) | 590/590 passed |
| System assurance subtotal | 824/824 passed |
| Separate local HTTPS checks | 17/17 passed |
| **Combined automated checks** | **841/841 passed; 0 failures** |
| Manual keyboard accessibility (historical baseline) | PASS |
| Local performance smoke test (historical baseline) | 180/180 requests succeeded |
| Logical database restore (historical baseline) | 29/29 tables restored and compared |
| OWASP dependency vulnerability scan (historical baseline) | PASS |
| Independent fresh installation (historical baseline) | PASS |
| Final user acceptance (historical baseline) | PASS |

Ordered synthetic database data remained unchanged after regression testing. Local HTTPS verified the trusted TLS handshake, security headers and session-cookie protections. See [test report](docs/TEST-REPORT.md), [browser verification](BROWSER-VERIFICATION.md) and [delivery checklist](docs/DELIVERY-CHECKLIST.md) for evidence and scope.

### Release downloads

| Asset | Purpose |
|---|---|
| [iaap-v1.0.1-demo-source.zip](https://github.com/LukeWuU/integrated-academic-administration-platform/releases/download/v1.0.1-demo/iaap-v1.0.1-demo-source.zip) | Tagged source snapshot |
| [student-information-management-system.war](https://github.com/LukeWuU/integrated-academic-administration-platform/releases/download/v1.0.1-demo/student-information-management-system.war) | Deployable application |
| [SHA256SUMS.txt](https://github.com/LukeWuU/integrated-academic-administration-platform/releases/download/v1.0.1-demo/SHA256SUMS.txt) | SHA-256 manifest |
| [COMMIT.txt](https://github.com/LukeWuU/integrated-academic-administration-platform/releases/download/v1.0.1-demo/COMMIT.txt) | Exact source commit |

All four GitHub-reported digests match the local records. Verify downloaded files against the checksum manifest before installation. See the [delivery checklist](docs/DELIVERY-CHECKLIST.md) for exact hashes and verification scope.

## Technology and prerequisites

- JDK 21 (the existing build targets Java 17), Apache Maven and Git
- Apache Tomcat 9 with Servlet 4.0 (`javax.servlet`), JSP and Apache Standard Taglibs 1.2.5 (JSTL 1.2)
- MySQL 8.4, JDBC and MySQL Connector/J
- Windows PowerShell 5.1 for the supplied automation scripts

Use supported, patched versions compatible with `pom.xml`. Set `JAVA_HOME` and `CATALINA_HOME` to the installed JDK and Tomcat directories, and add Maven and Git to PATH. Verify the environment from the repository root:

```powershell
java -version
javac -version
mvn -version
git --version
Get-Service -Name MySQL84
```

## Database setup

For an existing initialized local demonstration, verify that MySQL is running and the `sims` schema and least-privileged `sims_app` account are available. For a fresh installation, review [database setup](docs/DATABASE.md), [deployment](docs/DEPLOYMENT.md) and the SQL files in `database/` before executing them. Apply the foundational schema, user, academic, financial and moral tables before dependent migrations and seed data. Follow the `database/MIGRATION-*.md` notes for prerequisites and verification; do not run every SQL file alphabetically or rerun migrations on an initialized database.

Create the application database account with its own password, not the MySQL root password. Configure the local MySQL login path `sims-local` for the supplied verification utilities:

```powershell
& "C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql_config_editor.exe" set `
    --login-path=sims-local --host=127.0.0.1 --user=sims_app --password
```

Enter the application database password at the prompt. On a new seeded database without initialized accounts, build the application and provision the local Windows credentials:

```powershell
mvn clean package
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\initialize-accounts-auto.ps1
```

Supply the existing application database password when requested. Keep generated credentials outside the repository under `%LOCALAPPDATA%\SIMS\Credentials`; Windows-protected credentials must be provisioned separately on each machine. Do not copy credentials, database dumps or real student records into this repository. Do not rerun initialization against an existing database or delete the initialization marker. Independent fresh installation was completed successfully on the historical acceptance baseline.

## Build and run

Stop other local Tomcat instances before building or deploying. In PowerShell at the repository root:

```powershell
mvn clean package
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-release-demo.ps1
```

The WAR is generated at `target/student-information-management-system.war`. The release demonstration uses a dedicated loopback-only Tomcat runtime. Open [the local application](http://localhost:8080/student-information-management-system/) in a browser. Stop the foreground server with Ctrl+C. The existing `scripts/deploy-and-start.ps1` remains available for the original development runtime.

## Usage

| Role | Example account | Access |
|---|---|---|
| Administrator | `admin` | Accounts, roles and administrative business modules |
| Teacher | `T20240001` | Assigned students, courses and grades; authorized academic and moral assessment workflows |
| Student | `S20240001` | Own information, grades, courses, academic and financial records, and permitted requests |

For an initialized demonstration account, copy its locally stored password when needed:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\copy-application-password.ps1 -Username admin
```

Enter the displayed image verification code in the browser. Use Logout to end the session. Clear the clipboard and any clipboard history after using it. Passwords are not included in the repository. See the [user guide](docs/USER-GUIDE.md) for workflows.

## Tests

Use only the original local synthetic database, with a backup and no concurrent writers. Stop the normal application server before running automated integration or assurance tests. The test runner creates a disposable loopback-only test instance and cleans up fixtures; it must never be used on production data or deployed as the normal application.

```powershell
mvn clean package
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\run-system-assurance.ps1
```

For the web integration suite alone:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\run-automated-web-tests.ps1
```

See [testing and limitations](docs/TEST-REPORT.md). Use actual test results rather than assuming a passing build proves correct behavior.

### Dependency vulnerability scanning

Obtain an activated [NVD API key](https://nvd.nist.gov/developers/request-an-api-key). Supply it to the current process through the `NVD_API_KEY` environment variable using an approved secret-handling method. Do not place its value in source control, command arguments or logs.

```powershell
mvn org.owasp:dependency-check-maven:13.1.0:check `
    "-DnvdApiKeyEnvironmentVariable=NVD_API_KEY" `
    "-DfailBuildOnCVSS=7" "-DfailOnError=true" "-Dformat=HTML"
```

Review `target/dependency-check-report.html` and the scan exit status. Archive the report privately before the next `mvn clean`. Remove the temporary environment variable with `Remove-Item Env:NVD_API_KEY -ErrorAction SilentlyContinue` in a `finally` block after use. A failed update or incomplete analysis is not a successful security scan.

## Local HTTPS

Stop the HTTP instance and start the HTTPS demonstration:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-release-demo.ps1 -Https
```

The dedicated server uses port 8443 and a short-lived local certificate. To check the local HTTP deployment in a second terminal, run `java scripts/support/ReleaseHttpCheck.java` while the HTTP instance is active. For HTTPS, pass the public certificate path printed by the HTTPS startup script as the single argument to the same Java helper. See [deployment](docs/DEPLOYMENT.md) for certificate verification; do not disable certificate validation or install the temporary certificate globally. Public deployment requires a trusted certificate, hardened server configuration, separate secrets and independent security testing.

## Repository structure

```text
README.md
pom.xml
database/          SQL schema, seed data and migration notes
src/main/java/     application code
src/main/webapp/   JSP, CSS and web configuration
src/test/java/     Java policy checks
scripts/           local automation and integration tests
docs/              technical reference and verification documentation
```

Technical references: [architecture](docs/ARCHITECTURE.md), [database](docs/DATABASE.md), [data dictionary](docs/generated/DATA-DICTIONARY.md), [user guide](docs/USER-GUIDE.md), [deployment](docs/DEPLOYMENT.md), [testing](docs/TEST-REPORT.md) and [release](docs/RELEASE.md).

## Limitations and security

This is a demonstration application for academic research and evaluation with synthetic data. Observed Chrome workflows, manual keyboard accessibility, OWASP dependency vulnerability scanning, independent fresh installation and final user acceptance passed on the historical acceptance baseline; these were not independently repeated for the final packaged artifact. Comprehensive cross-browser compatibility, exact viewport boundaries, broader accessibility conformance, large-scale performance and production readiness remain outside the confirmed scope. Use synthetic data only; never distribute credentials, private keys, database backups or personal records. No open-source license is assumed; confirm distribution rights before reuse or public redistribution.

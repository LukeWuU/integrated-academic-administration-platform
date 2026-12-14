# Student Information Management System (SIMS)

SIMS is a Java web application for academic administration. It provides role-based access for administrators, teachers and students to manage or view student profiles, grades, courses, textbooks, classes, dormitories, academic status, tuition, scholarships and moral education records. The repository is intended for development and evaluation with synthetic data.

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

Supply the existing application database password when requested. Keep generated credentials outside the repository under `%LOCALAPPDATA%\SIMS\Credentials`; Windows-protected credentials must be provisioned separately on each machine. Do not copy credentials, database dumps or real student records into this repository. Do not rerun initialization against an existing database or delete the initialization marker. Fresh installation has not yet been independently verified.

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

This is a demonstration application. Manual browser verification was limited to Chrome on Windows. Fresh installation, production deployment, accessibility and large-scale performance require further validation. Use synthetic data only; never distribute credentials, private keys, database backups or personal records. No open-source license is assumed; confirm distribution rights before reuse or public redistribution.

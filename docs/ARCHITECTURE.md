# System architecture

## Layers

```mermaid
flowchart TD
    B[Browser: HTML / CSS / JSP output] --> T[Tomcat 9 / Servlet 4.0]
    T --> F[Security headers and session guard]
    F --> C[Servlet controllers]
    C --> S[Authentication and business services]
    S --> D[JDBC queries and transactions]
    D --> M[(MySQL 8.4 / sims)]
    C --> V[JSP / JSTL views under WEB-INF]
    V --> B
```

The diagram is a logical view, not a guarantee of filter ordering. Controllers validate requests and apply role/record scope; services perform business checks and database access. The existing authentication DAO loads account data. JSPs render the model and shared navigation; protected JSPs are not direct public endpoints. Database constraints and transactions complement application validation.

## Main routes

| Route | Module |
|---|---|
| `/login`, `/captcha`, `/logout` | Authentication and session lifecycle |
| `/dashboard` | Role-specific home |
| `/system/overview`, `/system/accounts`, `/system/roles` | System management and authorization |
| `/account/password` | Self-service password changes |
| `/students` | Student information |
| `/grades` | Grade information and requests |
| `/courses` | Courses, textbooks, assignments and selections |
| `/classes` | Class information |
| `/dormitories` | Dormitory information |
| `/status` | Academic status and authorized finance information |
| `/moral` | Moral education |

## Cross-cutting behavior

- Session cookie tracking, HttpOnly, SameSite=Lax, login/session renewal and CSRF protection.
- Role and record-level checks on the server; hiding a menu does not grant or deny server access by itself.
- Generic English error views preserve status codes; user-controlled HTML is escaped in tested paths.
- Security headers include nosniff, DENY framing, no-referrer, a limited CSP and HSTS for secure requests. The CSP is not a strict script policy.
- Grade import and the tested data mutations use bounded validation and transactional handling. Concurrency coverage is limited to the verified scenarios.

## Directory structure

`src/main/java/com/sims` contains application code; `src/main/webapp/WEB-INF/views` contains protected JSP views; `assets/css` contains stylesheets. `src/test/java` contains independent checks; `scripts` contains local build/deployment/test helpers; `database` contains schema and migration scripts. `target` is generated, not source. Local credentials, backups and detailed logs stay outside the repository.

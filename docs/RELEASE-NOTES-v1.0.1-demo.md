# Integrated Academic Administration Platform v1.0.1-demo

**Release type:** Demonstration pre-release

## Changes

- Renamed the repository and application display name to Integrated Academic Administration Platform.
- Updated login, dashboard, module and health-check branding.
- Corrected unused imports and a constant-comparison warning in Java policy tests without changing the business logic or expected test counts.
- Updated documentation links and parameterized release packaging.
- Preserved the existing Maven artifact ID, WAR filename, Tomcat context path, database schema and local credential identifiers for compatibility.

## Verification

The renamed application at commit `ca56dc8bcff2a20701fdb29578c20d5acdb9a566` passed the following local regression checks:

| Verification | Passed | Failed |
|---|---:|---:|
| Java policy checks | 234/234 | 0 |
| Web integration checks | 590/590 | 0 |
| System assurance | 824/824 | 0 |
| Local HTTPS checks | 17/17 | 0 |
| **Combined automated checks** | **841/841** | **0** |

Maven compilation and WAR packaging passed. The login page displayed the new platform name. Local HTTPS verified the trusted TLS handshake, security headers, session-cookie protections and default Tomcat application isolation. The listener was restricted to 127.0.0.1:8443.

The original demonstration also passed manual keyboard accessibility, OWASP dependency scanning, independent fresh installation, logical restore and final user acceptance. These are historical acceptance results, not new measurements from the branding regression.

## Release files

- `iaap-v1.0.1-demo-source.zip` — tagged source snapshot
- `student-information-management-system.war` — deployable Java application
- `SHA256SUMS.txt` — SHA-256 manifest
- `COMMIT.txt` — exact packaged source commit

Verify the packaged commit against the release tag and compare downloaded files with the manifest. The versioned packaging and documentation changes follow the tested application commit; run the packaging assurance and local HTTPS check on the final artifact before publishing.

## Documentation

- [README](https://github.com/LukeWuU/integrated-academic-administration-platform/blob/main/README.md)
- [System test report](https://github.com/LukeWuU/integrated-academic-administration-platform/blob/main/docs/TEST-REPORT.md)
- [Deployment guide](https://github.com/LukeWuU/integrated-academic-administration-platform/blob/main/docs/DEPLOYMENT.md)
- [Delivery checklist](https://github.com/LukeWuU/integrated-academic-administration-platform/blob/main/docs/DELIVERY-CHECKLIST.md)
- [Original experimental source commit](https://github.com/LukeWuU/integrated-academic-administration-platform/commit/7a36554c8f3d4bbd1eccec83cf4f40cf907f533e)

## Scope

This version is intended for academic research and local demonstration using synthetic data. The automated regression passed; it is not a guarantee of production readiness, comprehensive browser compatibility or exhaustive security coverage.

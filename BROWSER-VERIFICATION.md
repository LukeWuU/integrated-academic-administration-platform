# Browser and Web Verification

**Overall result: PASS — all executed automated system assurance, manual keyboard accessibility and release HTTPS checks passed.**

Tested source commit: `7a36554c8f3d4bbd1eccec83cf4f40cf907f533e`

These results apply to the historical tagged demonstration baseline. The final published package verification is recorded below.

| Verification suite | Total | Passed | Failed |
|---|---:|---:|---:|
| Java policy checks | 234 | 234 | 0 |
| Web integration checks (12 suites) | 590 | 590 | 0 |
| System assurance subtotal | 824 | 824 | 0 |
| Separate release HTTPS checks | 17 | 17 | 0 |
| **Combined executed checks** | **841** | **841** | **0** |

## Verification summary

- Authentication, CAPTCHA, session management, role-based authorization, application modules, and automated interface checks passed.
- Ordered synthetic database data remained unchanged after the regression suites.
- The local release package passed integrity checks.
- Local HTTPS verification passed, including the trusted TLS handshake, security headers, Secure/HttpOnly/SameSite session cookie attributes, and HSTS.
- The release HTTPS listener was bound to loopback (127.0.0.1:8443).

## Browser review scope

The existing test report records successful observed Chrome flows on Windows 11. Full keyboard accessibility was manually verified; all keyboard checks passed. Device simulation covered selected viewport sizes; independent browser-engine compatibility and all exact viewport boundaries were not established. The automated and local HTTPS results do not establish production deployment readiness or exhaustive security coverage.

See [System assurance test report](docs/TEST-REPORT.md) for the detailed test scope.

**SYSTEM ASSURANCE: PASS — 824/824**  
**RELEASE HTTP CHECK: PASS — 17/17**  
**MANUAL KEYBOARD ACCESSIBILITY: PASS**

## Application regression before final packaging

Source commit: `ca56dc8bcff2a20701fdb29578c20d5acdb9a566`.

- New login-page branding: PASS.
- System assurance: 824/824 PASS.
- Local HTTPS verification: 17/17 PASS.
- HTTPS listener: 127.0.0.1:8443.
- Combined automated regression: **841/841 PASS; 0 failures**.

This regression is separate from the historical manual keyboard and cross-browser review scope above.

## Final published package verification

Release: [v1.0.1-demo](https://github.com/LukeWuU/integrated-academic-administration-platform/releases/tag/v1.0.1-demo). Source commit: `6a77505be331b396214f44da207858aa7d052dab`.

| Verification | Result |
|---|---|
| System assurance | 824/824 PASS |
| Web integration (included above) | 590/590 PASS |
| Automated interface checks (included in web integration) | 49/49 PASS |
| Final packaged WAR local HTTPS | 17/17 PASS |
| Combined automated checks | 841/841 PASS; zero failures |
| Package WAR hash versus built WAR | Match |

The final HTTPS verification confirmed the login response, CAPTCHA field, trusted local TLS handshake, security headers, session cookie protections and default application isolation. Historical manual keyboard and browser checks remain recorded above and are not claimed as a new manual review of the final artifact.

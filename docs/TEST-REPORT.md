# Accepted system assurance results

The original acceptance results below apply to the historical demonstration baseline (`v1.0.0-demo`, source commit `7a36554c8f3d4bbd1eccec83cf4f40cf907f533e`). The final published demonstration verification is recorded separately at the end of this report.

This report documents the accepted Subset 12 local test results and subsequent release acceptance. Preserve the original evidence privately. Re-run the checks after changes to the release source or dependencies.

| Independent policy suite | Passed / Total |
|---|---:|
| Login | 16/16 |
| Session | 17/17 |
| Management | 20/20 |
| Student | 20/20 |
| Grade | 22/22 |
| Course | 24/24 |
| Class | 20/20 |
| Dormitory | 28/28 |
| Status | 33/33 |
| Moral | 34/34 |
| **Total** | **234/234** |

| Web suite | Passed / Total |
|---|---:|
| Management | 39/39 |
| Authentication | 30/30 |
| Session | 22/22 |
| Students | 30/30 |
| Grades | 41/41 |
| Courses | 51/51 |
| Classes | 52/52 |
| Dormitories | 78/78 |
| Status | 84/84 |
| Moral | 71/71 |
| Interface | 49/49 |
| Assurance | 43/43 |
| **Total** | **590/590** |

**Combined: 824/824, 0 failures.** The 43 assurance checks are included in the 590; the 180 performance requests, browser checks and restore checks are separate. The earlier helper ExecutionException was followed by successful focused and full retests; the original inner exception was not recorded.

## Performance: complete second run

Local authenticated Student Information reads, four synthetic students, three role sessions, nine excluded warm-up requests.

| Workers | Requests | Errors | Mean ms | P50 ms | P95 ms | Max ms | req/s |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 30 | 0 | 22.98 | 22.87 | 25.44 | 25.70 | 43.49 |
| 5 | 50 | 0 | 33.71 | 33.22 | 39.97 | 42.74 | 144.68 |
| 10 | 100 | 0 | 60.78 | 57.92 | 98.04 | 131.92 | 152.31 |

Targets were 3000/5000/10000 ms P95. All met; 180/180 measured requests succeeded. A separate earlier run also reported 180/180, not pooled with the final run. This is a smoke load test, not a capacity claim or a production SLA.

## Additional evidence

- Logical backup restored 29/29 tables into an isolated schema; table definitions and ordered data compared successfully. Ordered data SHA-256 matched before and after regression; sequence metadata and server-level recovery were outside scope.
- Two concurrent duplicate student creations gave one HTTP 302 and one HTTP 409; one committed row, consistent derived counts and fixture cleanup were checked.
- Normal HTTP 8080 login returned 200 with the expected headers and HttpOnly/SameSite cookie checks. Database baseline counts and five derived-count consistency checks matched.
- Browser and interface verification: all executed checks passed, including observed Chrome workflows on Windows 11 and all 49 automated interface checks. Full keyboard accessibility was manually verified; all keyboard checks passed. Browser review also covered observed Chrome flows and selected simulated viewport sizes; comprehensive cross-browser and exact viewport-boundary assessments are separate from this acceptance result.
- Security: selected input, escaping, authentication, CSRF, access control and error scenarios only. A strict script CSP, exhaustive penetration testing, long-duration load, dependency vulnerability scan, production HTTPS and full disaster recovery were not demonstrated in Subset 12.

## Subset 13 release verification

- Local HTTPS verification: **17/17 passed, 0 failures**, including trusted TLS, security headers, session cookie attributes and default application isolation.
- Local release package: **PASS**; SHA-256 integrity checks passed.
- Combined executed system assurance and release HTTPS checks: **841/841 passed, 0 failures**.

## Additional release acceptance

- OWASP dependency vulnerability scan: **PASS** — subsequent scan completed successfully after the earlier NVD update failure.
- Independent fresh installation: **PASS**.
- Final user acceptance: **PASS**.
- Release publication: **PASS**; all four custom assets were uploaded to the original `v1.0.0-demo` release. The old public Release and its tag were subsequently removed; the original source commit remains in the main branch history. Original source: [commit 7a36554](https://github.com/LukeWuU/integrated-academic-administration-platform/commit/7a36554c8f3d4bbd1eccec83cf4f40cf907f533e).

These additional acceptance results are separate from the 841 counted automated checks. Retain the detailed scan and installation records with the original verification evidence.

**Overall result: PASS — automated acceptance, manual keyboard accessibility, local HTTPS, dependency scanning, independent fresh installation and final user acceptance passed within the demonstration scope.**

## Application regression before final packaging

Tested source commit: `ca56dc8bcff2a20701fdb29578c20d5acdb9a566`.

| Verification | Result |
|---|---|
| Maven clean package | PASS; 37 application and 15 test sources compiled |
| Java policy checks | 234/234 passed |
| Web integration checks | 590/590 passed |
| System assurance | 824/824 passed |
| Local HTTPS | 17/17 passed |
| **Combined automated checks** | **841/841 passed; 0 failures** |
| Login page branding | PASS |
| HTTPS listener | 127.0.0.1:8443 |

The local HTTPS checker verified the trusted TLS handshake, response headers, cookie attributes and default application isolation. These are new regression results from the supplied local execution output, not a new production certification. Historical performance values, manual checks, dependency scan, restore and independent installation evidence are not represented as newly measured. The subsequent final package was separately verified as recorded below.

## Final published release verification - v1.0.1-demo

Source commit: `6a77505be331b396214f44da207858aa7d052dab`. The final local package was rebuilt from this exact commit, and the built WAR and packaged WAR hashes matched before the HTTPS check.

| Verification | Result |
|---|---|
| Maven build and package integrity | PASS |
| Java policy checks | 234/234 passed |
| Web integration checks | 590/590 passed |
| System assurance | 824/824 passed |
| Ordered synthetic database data | Unchanged after all suites |
| Final packaged WAR local HTTPS | 17/17 passed |
| **Combined automated checks** | **841/841 passed; zero failures** |
| Annotated tag and packaged commit | Match |
| GitHub publication | PASS - published pre-release |
| Uploaded custom assets | 4/4 |
| GitHub-reported SHA-256 versus local records | 4/4 match |

The final HTTPS check verified login availability, CAPTCHA field presence, no-store caching, nosniff, framing denial, referrer policy, CSP presence, HttpOnly/SameSite/Secure cookies, trusted local TLS, HSTS and default application isolation. The final artifact was tested in a loopback-only demonstration runtime. No historical acceptance test is counted again as a new measurement. The remote digest comparison was not an independent re-download.

See [published release](https://github.com/LukeWuU/integrated-academic-administration-platform/releases/tag/v1.0.1-demo) and [delivery checklist](DELIVERY-CHECKLIST.md) for asset integrity details.

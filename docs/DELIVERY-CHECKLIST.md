# Final delivery checklist

**Delivery:** Student Information Management System (SIMS) v1.0.0-demo  
**Release status:** Published pre-release — December 14, 2026  
**Release source commit:** `7a36554c8f3d4bbd1eccec83cf4f40cf907f533e`

[Release page](https://github.com/LukeWuU/student-information-management-system/releases/tag/v1.0.0-demo) | [Test report](TEST-REPORT.md) | [Browser verification](../BROWSER-VERIFICATION.md)

## Demonstration delivery

| Gate | Status | Evidence |
|---|---|---|
| Accepted Subset 12 baseline | PASS | 824/824 automated checks, 0 failures |
| Source and migration inventory | RECORDED | SQL files, migration notes, generated data dictionary and inventory; fresh installation confirmed separately |
| Build and regression | PASS | Local build and release packaging completed; assurance 824/824 |
| Manual keyboard accessibility | PASS (reported) | Project tester confirmed all keyboard checks passed |
| Local performance smoke test | PASS | 180/180 measured requests succeeded |
| Logical database backup and restore | PASS | 29/29 tables restored and compared |
| Database regression integrity | PASS | Ordered synthetic data hash unchanged |
| Local HTTPS smoke test | PASS | 17/17 checks passed; loopback-only listener |
| Dependency vulnerability review | PASS (reported) | Project tester confirmed successful OWASP Dependency-Check rerun after the earlier NVD update failure |
| Fresh installation | PASS (reported) | Project tester confirmed successful independent clean-environment installation |
| Source and staged secret audit | PARTIAL / REVIEW | Packaging audit completed; independent manual review of all public source, history and assets not established |
| Git commit and local package | PASS | Source archive, tested WAR, commit identifier and SHA-256 manifest generated |
| Remote branch and tag | PASS | Published tag pins the tested commit; subsequent main updates are documentation |
| GitHub release | PASS | v1.0.0-demo published as a pre-release |
| Custom release assets | PASS | Four files uploaded |
| Remote asset integrity | PASS (digest comparison) | GitHub-reported SHA-256 digests for ZIP, WAR and COMMIT.txt match local records |
| Final demonstration approval | PASS (confirmed) | Project owner explicitly confirmed final user acceptance |
| Production deployment | OUT OF SCOPE | Separate readiness and security verification required |

**Automated acceptance result: 841/841 passed, 0 failures (824 system assurance + 17 local HTTPS).** Manual keyboard verification, the performance requests and database restore are separate and not added to this count.

**Final user acceptance: PASS (owner confirmed).** Dependency scanning and independent installation also passed as reported by the project tester; the detailed scan and installation logs were not independently reviewed for this documentation update.

## Published release assets

| File | Size (bytes) | SHA-256 verification |
|---|---:|---|
| `sims-v1.0.0-demo-source.zip` | 291122 | Matches original local record |
| `student-information-management-system.war` | 4547773 | Matches original local record |
| `COMMIT.txt` | 42 | Matches original local record |
| `SHA256SUMS.txt` | 282 | Uploaded; GitHub digest recorded |

Remote verification used GitHub-reported digests rather than an independent re-download and hash computation. Downloaders should verify files using the checksum manifest.

## Remaining validation and scope

- Retain the successful dependency scan report privately and review relevant platform advisories before external deployment.
- Retain independent fresh-installation evidence; verify comprehensive browser compatibility, precise viewport boundaries and broader accessibility conformance as needed.
- Confirm distribution rights and review public source/history/assets for sensitive data; never publish credentials, private keys, raw logs, actual student records or private database backups.
- Keep demonstration delivery separate from production readiness. Use a new reviewed release and matching checksums if the application artifacts change.

The published tag and release files remain fixed to the tested source commit. Documentation updates on `main` are not included in the original release source ZIP.

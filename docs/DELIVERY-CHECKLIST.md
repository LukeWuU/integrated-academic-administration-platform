# Final delivery checklist

**Delivery:** Integrated Academic Administration Platform — v1.0.0-demo (original SIMS release)  
**Release status:** Published pre-release  
**Release source commit:** `7a36554c8f3d4bbd1eccec83cf4f40cf907f533e`

[Releases page](https://github.com/LukeWuU/integrated-academic-administration-platform/releases) | [Test report](TEST-REPORT.md) | [Browser verification](../BROWSER-VERIFICATION.md)

## Demonstration delivery

| Gate | Status | Evidence |
|---|---|---|
| Accepted Subset 12 baseline | PASS | 824/824 automated checks, 0 failures |
| Source and migration inventory | RECORDED | SQL files, migration notes, generated data dictionary and inventory; fresh installation confirmed separately |
| Build and regression | PASS | Local build and release packaging completed; assurance 824/824 |
| Manual keyboard accessibility | PASS | All manual keyboard checks passed |
| Local performance smoke test | PASS | 180/180 measured requests succeeded |
| Logical database backup and restore | PASS | 29/29 tables restored and compared |
| Database regression integrity | PASS | Ordered synthetic data hash unchanged |
| Local HTTPS smoke test | PASS | 17/17 checks passed; loopback-only listener |
| Dependency vulnerability review | PASS | OWASP Dependency-Check rerun passed |
| Fresh installation | PASS | Independent clean-environment installation passed |
| Source and staged secret audit | PARTIAL / REVIEW | Packaging audit completed; independent manual review of all public source, history and assets not established |
| Git commit and local package | PASS | Source archive, tested WAR, commit identifier and SHA-256 manifest generated |
| Remote branch and tag | PASS | Published tag pins the tested commit; subsequent branding and documentation updates on main do not alter the tag |
| GitHub release | PASS | v1.0.0-demo published as a pre-release |
| Custom release assets | PASS | Four files uploaded |
| Remote asset integrity | PASS (digest comparison) | GitHub-reported SHA-256 digests for ZIP, WAR and COMMIT.txt match local records |
| Final demonstration approval | PASS | Final user acceptance completed |
| Production deployment | OUT OF SCOPE | Separate readiness and security verification required |

**Automated acceptance result: 841/841 passed, 0 failures (824 system assurance + 17 local HTTPS).** Manual keyboard verification, the performance requests and database restore are separate and not added to this count.

**Final user acceptance: PASS.** Dependency scanning and independent installation also passed. Retain the detailed scan and installation records with the original verification evidence.

## Historical release assets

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

The published tag and release files remain fixed to the tested source commit. Branding and documentation updates on `main` are not included in the original release source ZIP.

## Renamed platform — v1.0.1-demo candidate

| Gate | Status |
|---|---|
| Renamed repository and interface branding | PASS |
| Maven build at `ca56dc8bcff2a20701fdb29578c20d5acdb9a566` | PASS |
| System assurance regression | 824/824 PASS |
| Local HTTPS regression | 17/17 PASS |
| Combined automated regression | 841/841 PASS |
| Versioned package, new tag and publication | PENDING |
| New release asset checksum verification | PENDING |

The original release remains unchanged until the replacement is published and its four assets are verified. Preserve a private copy of the original package before retiring that public release. See [candidate release notes](RELEASE-NOTES-v1.0.1-demo.md) and [release guide](RELEASE.md).

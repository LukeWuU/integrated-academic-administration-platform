# Final delivery checklist

**Delivery:** Integrated Academic Administration Platform - v1.0.1-demo  
**Release status:** Published pre-release  
**Release source commit:** `6a77505be331b396214f44da207858aa7d052dab`

[Release page](https://github.com/LukeWuU/integrated-academic-administration-platform/releases/tag/v1.0.1-demo) | [Test report](TEST-REPORT.md) | [Browser verification](../BROWSER-VERIFICATION.md)

## Final demonstration delivery

| Gate | Status | Evidence |
|---|---|---|
| Maven build and WAR packaging | PASS | Final package built from the tagged source |
| Java policy checks | PASS | 234/234 |
| Web integration checks | PASS | 590/590, including 49 interface checks |
| System assurance | PASS | 824/824, zero failures |
| Database regression integrity | PASS | Ordered synthetic data unchanged after all suites |
| Local HTTPS verification | PASS | Final packaged WAR: 17/17, zero failures |
| Local package integrity | PASS | Built and packaged WAR SHA-256 matched; source archive, commit and manifest generated |
| Git tag | PASS | Annotated v1.0.1-demo resolves to the exact packaged commit |
| GitHub publication | PASS | Published demonstration pre-release |
| Custom release assets | PASS | Four of four uploaded |
| Remote asset integrity | PASS (digest comparison) | All four GitHub-reported SHA-256 digests match local records |
| Release notes | PASS | Published text matches the corrected ASCII repository notes |
| Previous public Release and tag | RETIRED | Old Release and tag removed; historical source commit retained |
| Source and staged secret audit | PARTIAL / REVIEW | Packaging audit completed; independent exhaustive review of all source, history and assets not established |
| Production deployment | OUT OF SCOPE | Separate readiness and security assessment required |

**Final automated acceptance: 841/841 passed, zero failures (824 system assurance + 17 local HTTPS).**

## Published release assets

| File | Size (bytes) | SHA-256 |
|---|---:|---|
| `iaap-v1.0.1-demo-source.zip` | 296945 | `6964a3e01403bd772ea0e83e00cdadd0be7dd9bb05c23920bd78f3e5585dde93` |
| `student-information-management-system.war` | 4547918 | `546c3436efbd6ac53dbf8de954f33eef93ec765b185fdb73b9c6363546bd28f9` |
| `SHA256SUMS.txt` | 282 | `56ed8baa7aee17723259f65bb5a182aca9329ac3b0576b4a8420297e709bcfdc` |
| `COMMIT.txt` | 42 | `1f1a5497796f45894628a1961e9991c1d38f5139de1118728ba24a43f4847823` |

Remote integrity verification used GitHub-reported digests compared with the supplied local SHA-256 records, not an independent re-download and hash computation. Downloaders should verify the files using the checksum manifest.

## Historical acceptance evidence

The original source baseline `7a36554c8f3d4bbd1eccec83cf4f40cf907f533e` recorded the following successful checks. These are retained for research traceability, not claimed as independently repeated on the final packaged artifact.

| Gate | Historical result |
|---|---|
| Manual keyboard accessibility | PASS |
| Local performance smoke test | PASS - 180/180 measured requests |
| Logical database backup and restoration | PASS - 29/29 tables restored and compared |
| OWASP dependency vulnerability scan | PASS |
| Independent fresh installation | PASS |
| Final user acceptance | PASS |

These checks are separate from the 841 automated checks. The previous public Release, its attached files and its tag have been removed. The [original source commit](https://github.com/LukeWuU/integrated-academic-administration-platform/commit/7a36554c8f3d4bbd1eccec83cf4f40cf907f533e) remains in the main branch history for research traceability.

## Remaining validation and scope

- Retain original and final test records, package hashes, scan and installation evidence privately.
- Confirm distribution rights and review public source, history and assets for sensitive data.
- Never publish credentials, private keys, raw logs, actual student records or private database backups.
- Comprehensive browser compatibility, precise viewport boundaries, broader accessibility conformance, production-scale performance and production deployment certification remain separate scopes.
- Keep the published tag and artifacts fixed. Any future application changes require a new reviewed package and corresponding verification.

See [release notes](RELEASE-NOTES-v1.0.1-demo.md) and [release guide](RELEASE.md).

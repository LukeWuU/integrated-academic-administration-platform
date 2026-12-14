# Subset 12 - Manual Browser Verification

Record actual results, browser/version, viewport dimensions and defects. Do not record passwords, cookie values, CSRF tokens or database contents beyond the synthetic records. Leave untested checks marked NOT TESTED. Use a second browser (preferably Firefox in addition to Chromium). Do not claim independent browser-engine coverage if only Chrome and Edge were tested.

| ID | Check | Expected | Actual |
|---|---|---|---|
| B01 | Login with wrong verification code | Rejected, new usable challenge | NOT TESTED |
| B02 | Login with correct current image, administrator | Dashboard, administrator menus | NOT TESTED |
| B03 | Session cookie attributes in DevTools (do not reveal value) | HttpOnly and SameSite=Lax | NOT TESTED |
| B04 | Desktop 1440px | Two columns, readable navigation and tables | NOT TESTED |
| B05 | Desktop 1024px | Two columns, accessible content | NOT TESTED |
| B06 | Tablet 768px | Tables scroll within their containers | NOT TESTED |
| B07 | Mobile 390px | Single column, readable controls | NOT TESTED |
| B08 | Mobile 375px | Single column; no page-wide horizontal overflow | NOT TESTED |
| B09 | Keyboard Tab and Shift+Tab | Focus visible, logical order | NOT TESTED |
| B10 | Keyboard Enter/Space | Search and expandable controls work | NOT TESTED |
| B11 | Teacher login and cross-account route | Authorized list; forbidden resource rejected | NOT TESTED |
| B12 | Student login and cross-account route | Own data only; forbidden resource rejected | NOT TESTED |
| B13 | Academic Status print preview, three roles | Forms/navigation hidden; data limited by role | NOT TESTED |
| B14 | Logout and browser Back/refresh | Protected page not usable after logout | NOT TESTED |
| B15 | Repeat basic login, student search, navigation and logout in second browser | Same functional behavior | NOT TESTED |

Production TLS/HSTS/Secure-cookie behavior is not verified by local HTTP testing. A browser screenshot does not prove server-side authorization; the HTTP regression suites supply separate evidence.

$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object 'System.Collections.Generic.List[string]'
$Marker = 'StatusTest-' + [guid]::NewGuid().ToString('N')
$FixtureStudents = @(1..3 | ForEach-Object { 'QS' + [guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant() })
$F = $FixtureStudents[0]
$F2 = $FixtureStudents[1]
$F3 = $FixtureStudents[2]
$Ids = ($FixtureStudents | ForEach-Object { "'$_'" }) -join ','
$Applicant = $null
$Before = $null
$FixtureReady = $false
$RunOK = $false
$CleanupOK = $false
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'A academic status test failed.' }
}
function Sql([string]$Query) {
    $Result = & $Mysql --login-path=sims-local --protocol=TCP --ssl-mode=REQUIRED --batch --skip-force --skip-column-names -D sims -e $Query
    if ($LASTEXITCODE -ne 0) { throw 'Database verification command failed.' }
    return ($Result -join "`n")
}
function Get-Token($Page) {
    $Match = [regex]::Match([string]$Page.Content,'name="csrfToken"\s+value="([A-Za-z0-9_-]{43})"')
    if (-not $Match.Success) {
        Write-Host "[ERROR] Form security token not found. HTTP status: $($Page.Status)"
        Write-Host "Academic status page marker: $($Page.Content -match 'id="status-panel"')"
        Write-Host "Login page marker: $($Page.Content -match 'id="login-panel"')"
        throw 'Form security token was not found.'
    }
    return $Match.Groups[1].Value
}
function Read-Captcha($Session) {
    $ImageFile = Join-Path ([IO.Path]::GetTempPath()) ('sims-status-captcha-'+[guid]::NewGuid().ToString('N')+'.png')
    $script:ImageFiles.Add($ImageFile)
    Invoke-WebRequest -Uri "$BaseUrl/captcha" -WebSession $Session -UseBasicParsing -TimeoutSec 30 -OutFile $ImageFile
    Start-Process -FilePath $ImageFile
    $Code = Read-Host 'Enter the four characters in the verification image (not a password)'
    if ($Code -notmatch '^[A-Za-z0-9]{4}$') { throw 'Expected four alphanumeric characters.' }
    return $Code
}
# Preserve repeated form field names on Windows PowerShell.
function Form-Body([System.Collections.IDictionary]$Fields) {
    $Pairs = foreach ($Field in $Fields.GetEnumerator()) {
        $Name = [uri]::EscapeDataString([string]$Field.Key)
        foreach ($Value in @($Field.Value)) {
            $Name + '=' + [uri]::EscapeDataString([string]$Value)
        }
    }
    return ($Pairs -join '&')
}
function Request($Session,[string]$Path,[string]$Method='Get',$Body=$null) {
    $Params = @{ Uri="$BaseUrl$Path"; Method=$Method; WebSession=$Session; UseBasicParsing=$true; TimeoutSec=30; ErrorAction='Stop' }
    if ($null -ne $Body) { $Params.Body=(Form-Body $Body); $Params.ContentType='application/x-www-form-urlencoded; charset=UTF-8' }
    try { $Response=Invoke-WebRequest @Params; return @{Status=[int]$Response.StatusCode; Content=[string]$Response.Content; Headers=$Response.Headers} }
    catch { if ($null -eq $_.Exception.Response) { throw 'HTTP request failed to connect.' }; return @{Status=[int]$_.Exception.Response.StatusCode; Content='';Headers=@{}} }
}
function Login([string]$Username) {
    $Credential = Import-Clixml -LiteralPath (Join-Path $Vault "application-$Username.xml")
    $Body=$null
    try {
        if ($Credential -isnot [pscredential] -or $Credential.UserName -cne $Username) { throw 'Invalid local application credential.' }
        $Session=New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $Page=Request $Session '/login'
        $Body=@{username=$Username; password=$Credential.GetNetworkCredential().Password; csrfToken=(Get-Token $Page); captcha=(Read-Captcha $Session)}
        $Result=Request $Session '/login' 'Post' $Body
        if ($Result.Status -ne 200 -or $Result.Content -notmatch 'id="dashboard-panel"') { throw 'Expected authenticated dashboard.' }
        return @{Session=$Session;Page=$Result}
    } finally {
        if ($null -ne $Body) { $Body.Clear() }
        if ($Credential -is [pscredential]) { $Credential.Password.Dispose() }
    }
}
function Snapshot {
    Sql 'SELECT * FROM college_info ORDER BY college_id; SELECT * FROM major_info ORDER BY major_id; SELECT * FROM class_info ORDER BY class_id; SELECT * FROM student_info ORDER BY student_id; SELECT * FROM teacher_info ORDER BY teacher_id; SELECT * FROM lesson_info ORDER BY teacher_id,course_id,class_time,class_id; SELECT * FROM dormitory_info ORDER BY dormitory_id; SELECT * FROM grade_info ORDER BY student_id,course_id; SELECT * FROM status_info ORDER BY status_id; SELECT * FROM tuition_info ORDER BY tuition_id; SELECT * FROM scholarship_info ORDER BY scholarship_id; SELECT * FROM status_history ORDER BY history_id; SELECT * FROM status_event ORDER BY event_id; SELECT * FROM graduation_destination ORDER BY status_id; SELECT * FROM scholarship_request ORDER BY request_id; SELECT account_id,username,role_id,enabled,SHA2(password_hash,256) FROM user_account ORDER BY account_id; SELECT * FROM role_permission ORDER BY role_id,permission_id; SELECT * FROM permission_info ORDER BY permission_id; SELECT * FROM dormitory_rating ORDER BY dormitory_id,rating_month; SELECT * FROM dormitory_request ORDER BY request_id; SELECT * FROM course_selection ORDER BY student_id,course_id; SELECT * FROM grade_request ORDER BY request_id;'
}
function Count-Mismatches {
    Sql 'SELECT (SELECT COUNT(*) FROM college_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id) OR teacher_count<>(SELECT COUNT(*) FROM teacher_info t WHERE t.college_id=c.college_id))+(SELECT COUNT(*) FROM major_info m WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id))+(SELECT COUNT(*) FROM class_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id))+(SELECT COUNT(*) FROM lesson_info l WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id))+(SELECT COUNT(*) FROM dormitory_info d WHERE resident_count<>(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id));'
}
function Page($Session,[string]$Path='/status') { Request $Session $Path }
function Has-Student($Result,[string]$Id) { $Result.Content.Contains(('data-student-id="'+$Id+'"')) }
function Post($Session,$Token,[hashtable]$Body) { $Body['csrfToken']=$Token; Request $Session '/status' 'Post' $Body }
function Update-Body([string]$State,[string]$Start='2024-09-01',[string]$End='', [string]$Reason=$Marker) { return @{action='update';student_id=$F;status_state=$State;enrollment_date=$Start;graduation_date=$End;degree='';punishment='';financial_aid='';study_score='';cet_score='';remark=$Marker;reason=$Reason} }
function Latest-Request { $Id=Sql "SELECT MAX(request_id) FROM scholarship_request WHERE student_id='$Applicant' AND reason='$Marker';"; if ($Id -notmatch '^[1-9][0-9]*$') { throw 'Temporary request not found.' }; return $Id }
try {
    if ($BaseUrl -notmatch '^http://127\.0\.0\.1:18080/') { throw 'Use the isolated local test runner only.' }
    $EncodedProbe=Form-Body @{keys=@('FIRST','A&B + C')}
    $EncodedLimit=Form-Body @{keys=@(1..51 | ForEach-Object { "A$_" })}
    if ($EncodedProbe -cne 'keys=FIRST&keys=A%26B%20%2B%20C' -or @($EncodedLimit -split '&').Count -ne 51) {
        throw 'Repeated form field encoding verification failed.'
    }
    Write-Host '[PASS] Repeated form field encoding verified.'
    # Do not alter a live or customized database. Require the original synthetic baseline.
    $Counts=Sql 'SELECT (SELECT COUNT(*) FROM student_info),(SELECT COUNT(*) FROM student_info WHERE student_name LIKE ''Demo Student %''),(SELECT COUNT(*) FROM status_info),(SELECT COUNT(*) FROM tuition_info),(SELECT COUNT(*) FROM scholarship_info),(SELECT COUNT(*) FROM status_history),(SELECT COUNT(*) FROM status_event),(SELECT COUNT(*) FROM graduation_destination),(SELECT COUNT(*) FROM scholarship_request),(SELECT COUNT(*) FROM permission_info),(SELECT COUNT(*) FROM role_permission);'
    if ($Counts -ne "4`t4`t4`t4`t2`t0`t0`t0`t0`t24`t28" -or (Sql "SELECT COUNT(*) FROM student_info WHERE (student_id IN ('S20240001','S20240002') AND class_id='CL0001') OR (student_id IN ('S20240003','S20240004') AND class_id='CL0002');") -ne '4') { throw 'Expected an untouched demonstration database. No test changes were made.' }
    $Applicant=Sql "SELECT s.student_id FROM student_info s JOIN user_account a ON a.student_id=s.student_id AND a.username=s.student_id LEFT JOIN scholarship_info sc ON sc.student_id=s.student_id WHERE sc.student_id IS NULL AND a.enabled=1 ORDER BY s.student_id LIMIT 1;"
    if ($Applicant -notmatch '^S2024000[1-4]$' -or (Sql "SELECT COUNT(*) FROM student_info WHERE student_id IN ($Ids);") -ne '0' -or @($FixtureStudents | Select-Object -Unique).Count -ne 3) { throw 'Invalid test fixture baseline.' }
    $Before=Snapshot
    $FixtureReady=$true
    Check 'Initial counts consistent' ((Count-Mismatches) -eq '0')
    Check 'Teacher academic permission installed' ((Sql "SELECT COUNT(*) FROM role_permission WHERE role_id='TEACHER' AND permission_id='status.read.assigned';") -eq '1')
    $Anon=New-Object Microsoft.PowerShell.Commands.WebRequestSession
    Check 'Anonymous access redirected' ((Page $Anon).Content -match 'id="login-panel"')
    $A=Login 'admin';$T=Login 'T20240001';$S=Login 'S20240001';$ApplicantLogin=Login $Applicant
    Check 'Menu visible for three authorized roles' ($A.Page.Content -match 'id="status-information-link"' -and $T.Page.Content -match 'id="status-information-link"' -and $S.Page.Content -match 'id="status-information-link"')
    $AP=Page $A.Session;$TP=Page $T.Session;$SP=Page $S.Session
    $AT=Get-Token $AP;$TT=Get-Token $TP;$ST=Get-Token $SP
    Check 'Administrator complete list' ($AP.Status -eq 200 -and (Has-Student $AP 'S20240001') -and (Has-Student $AP 'S20240004'))
    Check 'Teacher assigned list' ($TP.Status -eq 200 -and (Has-Student $TP 'S20240002') -and -not (Has-Student $TP 'S20240003'))
    Check 'Student own list' ($SP.Status -eq 200 -and (Has-Student $SP 'S20240001') -and -not (Has-Student $SP 'S20240002'))
    Check 'Protected response is not cacheable' ($AP.Headers['Cache-Control'] -match 'no-store')
    Check 'Teacher other-class access denied' ((Page $T.Session '/status?id=S20240003').Status -eq 404)
    Check 'Student other-record access denied' ((Page $S.Session '/status?id=S20240002').Status -eq 404)
    $TD=Page $T.Session '/status?id=S20240001';$SD=Page $S.Session '/status?id=S20240001';$AD=Page $A.Session '/status?id=S20240001'
    Check 'Teacher finance and disciplinary information hidden' ($TD.Status -eq 200 -and $TD.Content -notmatch 'Tuition Information|Scholarship Information|Punishment summary|Financial aid summary|Rewards and Disciplinary Records')
    Check 'Teacher authorized grades and credits' ($TD.Content -match 'id="status-grades"' -and $TD.Content -match 'Earned credits: 4')
    Check 'Student own grades and credits' ($SD.Content -match 'id="status-grades"' -and $SD.Content -match 'Earned credits: 4')
    Check 'Student own tuition visible' ($SD.Content -match 'Tuition Information' -and $SD.Content -notmatch 'id="tuition-form"')
    Check 'Administrator finance editor available' ($AD.Content -match 'id="tuition-form"' -and $AD.Content -match 'id="award-form"')
    Check 'Print-ready authorized detail' ($AD.Content -match 'id="academic-detail"' -and $AD.Content -match '/assets/css/status.css')
    Check 'Student ID search' ((Has-Student (Page $A.Session '/status?q=S20240002') 'S20240002') -and -not (Has-Student (Page $A.Session '/status?q=S20240002') 'S20240001'))
    Check 'Class filter' ((Has-Student (Page $A.Session '/status?class_id=CL0002') 'S20240003') -and -not (Has-Student (Page $A.Session '/status?class_id=CL0002') 'S20240001'))
    Check 'Student cannot probe classmates' (-not (Has-Student (Page $S.Session '/status?q=S20240002') 'S20240002'))
    Check 'Literal wildcard search' (-not (Has-Student (Page $A.Session '/status?q=%25') 'S20240001'))
    Check 'Teacher mutation denied' ((Post $T.Session $TT @{action='register';student_id='S20240003'}).Status -eq 403)
    Check 'Student finance mutation denied' ((Post $S.Session $ST @{action='deleteTuition';student_id='S20240001';confirm='DELETE'}).Status -eq 403)
    Check 'Missing CSRF rejected' ((Request $A.Session '/status' 'Post' @{action='register';student_id='S20240001'}).Status -eq 403)
    Check 'Duplicate registration rejected' ((Post $A.Session $AT @{action='register';student_id='S20240001'}).Status -eq 409)
    foreach($Id in $FixtureStudents){
        $Body=@{action='create';student_id=$Id;student_name='Temporary Academic Student';class_id='CL0001';dormitory_id='';csrfToken=$AT;remark=$Marker;enrollment_date='2024-09-01'}
        if ((Request $A.Session '/students' 'Post' $Body).Status -ne 200) { throw 'Temporary student creation failed.' }
    }
    Check 'Temporary profiles created' ((Sql "SELECT COUNT(*) FROM student_info WHERE student_id IN ($Ids);") -eq '3' -and (Count-Mismatches) -eq '0')
    Check 'Six-row pagination' ((Page $A.Session '/status').Content -match '7 records \| Page 1 of 2' -and (Page $A.Session '/status?page=2').Content -match '7 records \| Page 2 of 2')
    Check 'Registration form and unregistered profile' ((Page $A.Session "/status?id=$F").Content -match 'Not registered')
    Check 'Invalid registration date denied' ((Post $A.Session $AT @{action='register';student_id=$F;enrollment_date='2025-02-29'}).Status -eq 400)
    Check 'Single registration with profile date' ((Post $A.Session $AT @{action='register';student_id=$F}).Status -eq 200 -and (Sql "SELECT CONCAT(status_state,':',enrollment_date) FROM status_info WHERE student_id='$F';") -eq 'ENROLLED:2024-09-01')
    Check 'Class registration of unregistered members' ((Post $A.Session $AT @{action='registerClass';class_id='CL0001'}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM status_info WHERE student_id IN ($Ids);") -eq '3')
    Check 'Empty class registration rejected' ((Post $A.Session $AT @{action='registerClass';class_id='CL0001'}).Status -eq 400)
    Check 'Batch deletion confirmation required' ((Post $A.Session $AT @{action='deleteBatch';keys=@($F2,$F3)}).Status -eq 400)
    Check 'Oversized deletion batch rejected' ((Post $A.Session $AT @{action='deleteBatch';keys=@(1..51 | ForEach-Object { "A$_" });confirm='DELETE'}).Status -eq 400)
    $RollbackBefore=Sql "SELECT COUNT(*) FROM status_info WHERE student_id='$F2';"
    $RollbackResponse=Post $A.Session $AT @{action='deleteBatch';keys=@($F2,'ZZZZZZZZZZZZZZZZ');confirm='DELETE'}
    $RollbackAfter=Sql "SELECT COUNT(*) FROM status_info WHERE student_id='$F2';"
    Write-Host "[INFO] Invalid batch: HTTP $($RollbackResponse.Status); records before: $RollbackBefore; records after: $RollbackAfter."
    Check 'Invalid batch rolls back previous deletion' ($RollbackResponse.Status -eq 404 -and $RollbackBefore -eq '1' -and $RollbackAfter -eq '1')
    Check 'Batch deletion preserves profiles' ((Post $A.Session $AT @{action='deleteBatch';keys=@($F2,$F3);confirm='DELETE'}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM status_info WHERE student_id IN ('$F2','$F3'); SELECT COUNT(*) FROM student_info WHERE student_id IN ('$F2','$F3');") -eq "0`n2")
    Check 'Temporary registration for withdrawal' ((Post $A.Session $AT @{action='register';student_id=$F2}).Status -eq 200)
    $Withdrawn=Update-Body 'WITHDRAWN';$Withdrawn.student_id=$F2
    Check 'Withdrawal history recorded' ((Post $A.Session $AT $Withdrawn).Status -eq 200)
    Check 'Withdrawn academic record archived without loss of history' ((Post $A.Session $AT @{action='deleteBatch';keys=$F2;confirm='DELETE'}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM status_info WHERE student_id='$F2' AND archived_at IS NOT NULL;") -eq '1' -and (Sql "SELECT COUNT(*) FROM status_history h JOIN status_info st ON st.status_id=h.status_id WHERE st.student_id='$F2';") -eq '1')
    Check 'Archived academic record is read-only' ((Post $A.Session $AT $Withdrawn).Status -eq 409 -and (Page $A.Session "/status?id=$F2").Content -match 'id="archived-record"')
    Check 'Archived record search' (Has-Student (Page $A.Session '/status?state=ARCHIVED') $F2)
    Check 'Invalid state rejected'  ((Post $A.Session $AT (Update-Body 'INVALID')).Status -eq 400)
    Check 'State change requires reason' ((Post $A.Session $AT (Update-Body 'SUSPENDED' '2024-09-01' '' '')).Status -eq 400)
    Check 'State change and history saved' ((Post $A.Session $AT (Update-Body 'SUSPENDED')).Status -eq 200 -and (Sql "SELECT CONCAT(h.old_state,':',h.new_state) FROM status_history h JOIN status_info st ON st.status_id=h.status_id WHERE st.student_id='$F';") -eq 'ENROLLED:SUSPENDED')
    Check 'State search' (Has-Student (Page $A.Session '/status?state=SUSPENDED') $F)
    Check 'History rendered' ((Page $A.Session "/status?id=$F").Content -match 'id="status-history"' -and (Page $A.Session "/status?id=$F").Content -match $Marker)
    Check 'History prevents academic deletion' ((Post $A.Session $AT @{action='deleteBatch';keys=$F;confirm='DELETE'}).Status -eq 409)
    Check 'Reward saved' ((Post $A.Session $AT @{action='event';student_id=$F;event_type='REWARD';event_date='2025-05-01';description=$Marker}).Status -eq 200)
    Check 'Disciplinary event saved' ((Post $A.Session $AT @{action='event';student_id=$F;event_type='PUNISHMENT';event_date='2025-05-02';description=$Marker}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM status_event e JOIN status_info st ON st.status_id=e.status_id WHERE st.student_id='$F';") -eq '2')
    Check 'Non-graduate destination rejected' ((Post $A.Session $AT @{action='destination';student_id=$F;destination_type='EMPLOYED';destination_name='Temporary Company'}).Status -eq 409)
    Check 'Graduation requires date' ((Post $A.Session $AT (Update-Body 'GRADUATED')).Status -eq 400)
    Check 'Graduation date ordering enforced' ((Post $A.Session $AT (Update-Body 'GRADUATED' '2024-09-01' '2024-01-01')).Status -eq 400)
    Check 'Future graduation date denied' ((Post $A.Session $AT (Update-Body 'GRADUATED' '2024-09-01' '9999-12-31')).Status -eq 400)
    Check 'Graduation saved' ((Post $A.Session $AT (Update-Body 'GRADUATED' '2024-09-01' '2025-06-30')).Status -eq 200 -and (Sql "SELECT status_state FROM status_info WHERE student_id='$F';") -eq 'GRADUATED')
    Check 'Destination type validation' ((Post $A.Session $AT @{action='destination';student_id=$F;destination_type='INVALID'}).Status -eq 400)
    Check 'Graduation destination saved' ((Post $A.Session $AT @{action='destination';student_id=$F;destination_type='EMPLOYED';destination_name='Temporary Company'}).Status -eq 200 -and (Sql "SELECT d.destination_type FROM graduation_destination d JOIN status_info st ON st.status_id=d.status_id WHERE st.student_id='$F';") -eq 'EMPLOYED')
    Check 'Graduate employment statistics rendered' ((Page $A.Session '/status').Content -match 'id="employment-statistics"' -and (Page $A.Session '/status').Content -match '2025')
    Check 'Recorded graduate cannot revert without history review' ((Post $A.Session $AT (Update-Body 'ENROLLED')).Status -eq 409)
    Check 'Negative tuition rejected' ((Post $A.Session $AT @{action='tuition';student_id=$F;amount='-1';payment_date='2024-09-01'}).Status -eq 400)
    Check 'Tuition record created' ((Post $A.Session $AT @{action='tuition';student_id=$F;amount='1200.50';payment_date='2024-09-01';remark=$Marker}).Status -eq 200 -and (Sql "SELECT amount FROM tuition_info WHERE student_id='$F';") -eq '1200.50')
    $TuitionId=Sql "SELECT tuition_id FROM tuition_info WHERE student_id='$F';"
    Check 'Tuition update preserves identifier' ((Post $A.Session $AT @{action='tuition';student_id=$F;amount='1300.25';payment_date='2024-09-01';remark=$Marker}).Status -eq 200 -and (Sql "SELECT CONCAT(tuition_id,':',amount) FROM tuition_info WHERE student_id='$F';") -eq "${TuitionId}:1300.25")
    Check 'Tuition deletion' ((Post $A.Session $AT @{action='deleteTuition';student_id=$F;confirm='DELETE'}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM tuition_info WHERE student_id='$F';") -eq '0')
    Check 'Scholarship record created' ((Post $A.Session $AT @{action='award';student_id=$F;scholarship_name='Temporary Award';amount='500.00';scholarship_quota='1';award_date='2025-05-01';remark=$Marker}).Status -eq 200 -and (Sql "SELECT amount FROM scholarship_info WHERE student_id='$F';") -eq '500.00')
    Check 'Scholarship amount updated' ((Post $A.Session $AT @{action='award';student_id=$F;scholarship_name='Temporary Award';amount='600.00';remark=$Marker}).Status -eq 200 -and (Sql "SELECT amount FROM scholarship_info WHERE student_id='$F';") -eq '600.00')
    Check 'Unlinked scholarship deleted' ((Post $A.Session $AT @{action='deleteAward';student_id=$F;confirm='DELETE'}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM scholarship_info WHERE student_id='$F';") -eq '0')
    $ApplicantPage=Page $ApplicantLogin.Session "/status?id=$Applicant";$PT=Get-Token $ApplicantPage
    Check 'Applicant can see application form' ($ApplicantPage.Content -match 'id="scholarship-application"')
    Check 'Impersonated scholarship application denied' ((Post $ApplicantLogin.Session $PT @{action='apply';student_id=$F;scholarship_name='Temporary Award';reason=$Marker}).Status -eq 403)
    Check 'Scholarship application created' ((Post $ApplicantLogin.Session $PT @{action='apply';student_id=$Applicant;scholarship_name='Temporary Award';reason=$Marker}).Status -eq 200)
    $Rid=Latest-Request
    Check 'Administrator review queue lists application' ((Page $A.Session '/status').Content.Contains(('data-queue-id="'+$Rid+'"')))
    Check 'Pending application cannot duplicate' ((Post $ApplicantLogin.Session $PT @{action='apply';student_id=$Applicant;scholarship_name='Temporary Award';reason=$Marker}).Status -eq 409)
    Check 'Teacher scholarship approval denied' ((Post $T.Session $TT @{action='approve';request_id=$Rid;amount='500';decision=$Marker}).Status -eq 403)
    Check 'Student cannot approve own request' ((Post $ApplicantLogin.Session $PT @{action='approve';request_id=$Rid;amount='500';decision=$Marker}).Status -eq 403)
    Check 'Administrator scholarship rejection' ((Post $A.Session $AT @{action='reject';request_id=$Rid;decision=$Marker}).Status -eq 200 -and (Sql "SELECT request_state FROM scholarship_request WHERE request_id=$Rid;") -eq 'REJECTED')
    Check 'Repeated decision rejected' ((Post $A.Session $AT @{action='reject';request_id=$Rid;decision=$Marker}).Status -eq 409)
    Check 'Rejected application can be resubmitted' ((Post $ApplicantLogin.Session $PT @{action='apply';student_id=$Applicant;scholarship_name='Temporary Award';reason=$Marker}).Status -eq 200)
    $Rid=Latest-Request
    Check 'Approval before material review rejected' ((Post $A.Session $AT @{action='approve';request_id=$Rid;amount='700';decision=$Marker}).Status -eq 409)
    Check 'Administrator material review' ((Post $A.Session $AT @{action='review';request_id=$Rid;decision=$Marker}).Status -eq 200 -and (Sql "SELECT request_state FROM scholarship_request WHERE request_id=$Rid;") -eq 'REVIEWED')
    Check 'Repeated material review rejected' ((Post $A.Session $AT @{action='review';request_id=$Rid;decision=$Marker}).Status -eq 409)
    Check 'Invalid approved amount rejected'  ((Post $A.Session $AT @{action='approve';request_id=$Rid;amount='-5';decision=$Marker}).Status -eq 400 -and (Sql "SELECT request_state FROM scholarship_request WHERE request_id=$Rid;") -eq 'REVIEWED')
    Check 'Approval creates award and links request' ((Post $A.Session $AT @{action='approve';request_id=$Rid;amount='700.00';decision=$Marker}).Status -eq 200 -and (Sql "SELECT CONCAT(r.request_state,':',sc.amount) FROM scholarship_request r JOIN scholarship_info sc ON sc.scholarship_id=r.scholarship_id WHERE r.request_id=$Rid;") -eq 'APPROVED:700.00')
    Check 'Applicant sees approval result' ((Page $ApplicantLogin.Session "/status?id=$Applicant").Content -match 'APPROVED' -and (Page $ApplicantLogin.Session "/status?id=$Applicant").Content -match '700.00')
    Check 'Approved award cannot be deleted directly' ((Post $A.Session $AT @{action='deleteAward';student_id=$Applicant;confirm='DELETE'}).Status -eq 409)
    Check 'Existing award prevents another application' ((Post $ApplicantLogin.Session $PT @{action='apply';student_id=$Applicant;scholarship_name='Another Award';reason=$Marker}).Status -eq 409)
    $RunOK=$true
} catch { Write-Host "[ERROR] Academic status suite stopped at line $($_.InvocationInfo.ScriptLineNumber)." -ForegroundColor Red }
finally {
    if ($FixtureReady) {
        try {
            # Remove only the uniquely tagged request records and fixture data. Original awards are never edited.
            Sql "START TRANSACTION; DELETE FROM scholarship_request WHERE student_id='$Applicant' AND reason='$Marker'; DELETE FROM scholarship_info WHERE student_id='$Applicant' AND remark='$Marker'; DELETE FROM scholarship_request WHERE student_id IN ($Ids); DELETE FROM scholarship_info WHERE student_id IN ($Ids); DELETE FROM tuition_info WHERE student_id IN ($Ids); DELETE e FROM status_event e JOIN status_info st ON st.status_id=e.status_id WHERE st.student_id IN ($Ids); DELETE h FROM status_history h JOIN status_info st ON st.status_id=h.status_id WHERE st.student_id IN ($Ids); DELETE d FROM graduation_destination d JOIN status_info st ON st.status_id=d.status_id WHERE st.student_id IN ($Ids); DELETE FROM status_info WHERE student_id IN ($Ids); DELETE FROM student_info WHERE student_id IN ($Ids); UPDATE college_info c SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id); UPDATE major_info m SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id); UPDATE class_info c SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id); UPDATE lesson_info l SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id); COMMIT;" | Out-Null
            Check 'Fixture cleanup and consistent counts' ((Count-Mismatches) -eq '0')
            Check 'Original data preserved' ((Snapshot) -ceq $Before)
            $CleanupOK=$true
        } catch { Write-Host '[ERROR] Fixture cleanup or baseline verification failed. Inspect the database backup before proceeding.' -ForegroundColor Red }
    }
    foreach($Image in $script:ImageFiles){Remove-Item -LiteralPath $Image -Force -ErrorAction SilentlyContinue}
}
Write-Host "Total Tests: $script:Total"
Write-Host "Passed: $script:Passed"
Write-Host "Failed: $($script:Total-$script:Passed)"
if($RunOK -and $CleanupOK -and $script:Passed -eq $script:Total){Write-Host 'OVERALL RESULT: PASS' -ForegroundColor Green;exit 0}
Write-Host 'OVERALL RESULT: FAIL' -ForegroundColor Red
exit 1

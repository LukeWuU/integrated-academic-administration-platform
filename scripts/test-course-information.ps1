$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object 'System.Collections.Generic.List[string]'
$FixtureCourses = @(1..5 | ForEach-Object { 'Q' + [guid]::NewGuid().ToString('N').Substring(0,7).ToUpperInvariant() })
$FixtureCourse = $FixtureCourses[0]
$FixtureBook = 'QB' + [guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant()
$Ids = ($FixtureCourses | ForEach-Object { "'$_'" }) -join ','
$FixtureTime = '2026-12-21T09:00:00'
$ChangedTime = '2026-12-22T10:00:00' 
$Before = $null
$FixtureReady = $false
$RunOK = $false
$CleanupOK = $true
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'A course information test failed.' }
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
        Write-Host "Course page marker: $($Page.Content -match 'id="course-panel"')"
        Write-Host "Login page marker: $($Page.Content -match 'id="login-panel"')"
        throw 'Form security token was not found.'
    }
    return $Match.Groups[1].Value
}
function Read-Captcha($Session) {
    $ImageFile = Join-Path ([IO.Path]::GetTempPath()) ('sims-course-captcha-'+[guid]::NewGuid().ToString('N')+'.png')
    $script:ImageFiles.Add($ImageFile)
    Invoke-WebRequest -Uri "$BaseUrl/captcha" -WebSession $Session -UseBasicParsing -TimeoutSec 30 -OutFile $ImageFile
    Start-Process -FilePath $ImageFile
    $Code = Read-Host 'Enter the four characters in the verification image (not a password)'
    if ($Code -notmatch '^[A-Za-z0-9]{4}$') { throw 'Expected four alphanumeric characters.' }
    return $Code
}
function Request($Session,[string]$Path,[string]$Method='Get',$Body=$null) {
    $Params = @{ Uri="$BaseUrl$Path"; Method=$Method; WebSession=$Session; UseBasicParsing=$true; TimeoutSec=30; ErrorAction='Stop' }
    if ($null -ne $Body) { $Params.Body=$Body; $Params.ContentType='application/x-www-form-urlencoded' }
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
    Sql 'SELECT * FROM course_info ORDER BY course_id; SELECT * FROM book_info ORDER BY book_id; SELECT * FROM lesson_info ORDER BY teacher_id,course_id,class_id,class_time; SELECT * FROM course_selection ORDER BY student_id,course_id; SELECT * FROM grade_info ORDER BY student_id,course_id; SELECT * FROM grade_request ORDER BY request_id; SELECT student_id,class_id FROM student_info ORDER BY student_id; SELECT account_id,username,enabled,SHA2(password_hash,256) FROM user_account ORDER BY account_id;'
}
function Course($Session,[string]$Path='/courses') { Request $Session $Path }
function Has-Course($Page,[string]$Id) { return $Page.Content.Contains(('data-course-id="'+$Id+'"')) }
function Post($Session,$Token,$Body) { $Body['csrfToken']=$Token; Request $Session '/courses' 'Post' $Body }
function Count-Rows($Page,[string]$Marker) { return [regex]::Matches($Page.Content,$Marker).Count }
function New-CourseBody([string]$Id,[string]$Name,[string]$Book='') { return @{action='courseCreate';course_id=$Id;course_name=$Name;period='32';credit='2';precourse='';book_id=$Book;remark='Temporary course integration fixture'} }
function New-LessonBody([string]$Action='lessonCreate') { return @{action=$Action;course_id=$FixtureCourse;teacher_id='T20240001';class_id='CL0001';class_time=$FixtureTime;remark='Temporary assignment';old_teacher_id='T20240001';old_class_id='CL0001';old_class_time=$FixtureTime} }
try {
    $Before=Snapshot
    if((Sql "SELECT COUNT(*) FROM course_info WHERE course_id IN ($Ids);") -ne '0' -or (Sql "SELECT COUNT(*) FROM book_info WHERE book_id='$FixtureBook';") -ne '0' -or (Sql "SELECT COUNT(*) FROM grade_request WHERE course_id IN ($Ids);") -ne '0'){throw 'Fixture identifier collision.'}
    $FixtureReady=$true
    Check 'Initial course and textbook records available' ((Sql 'SELECT COUNT(*) FROM course_info;') -eq '2' -and (Sql 'SELECT COUNT(*) FROM book_info;') -eq '2')
    $Anonymous=New-Object Microsoft.PowerShell.Commands.WebRequestSession
    Check 'Anonymous course access redirected' ((Course $Anonymous).Content -match 'id="login-panel"')
    $A=Login 'admin';$T=Login 'T20240001';$S=Login 'S20240001'
    Check 'Course menu visible to authorized roles' ($A.Page.Content -match 'id="course-information-link"' -and $T.Page.Content -match 'id="course-information-link"' -and $S.Page.Content -match 'id="course-information-link"')
    $AP=Course $A.Session;$TP=Course $T.Session;$SP=Course $S.Session
    Check 'Administrator course list' ((Has-Course $AP 'C0000001') -and (Has-Course $AP 'C0000002'))
    Check 'Teacher assigned course list' ((Has-Course $TP 'C0000001') -and -not (Has-Course $TP 'C0000002'))
    Check 'Student class course list' ((Has-Course $SP 'C0000001') -and -not (Has-Course $SP 'C0000002'))
    Check 'Protected page cache control' ($AP.Headers['Cache-Control'] -match 'no-store')
    Check 'Teacher unassigned course detail denied' ((Course $T.Session '/courses?id=C0000002').Status -eq 404)
    Check 'Student other-class course detail denied' ((Course $S.Session '/courses?id=C0000002').Status -eq 404)
    Check 'Course name filter' ((Has-Course (Course $A.Session '/courses?q=Database') 'C0000001') -and -not (Has-Course (Course $A.Session '/courses?q=Database') 'C0000002'))
    Check 'Teacher filter' ((Has-Course (Course $A.Session '/courses?teacher=T20240002') 'C0000002') -and -not (Has-Course (Course $A.Session '/courses?teacher=T20240002') 'C0000001'))
    Check 'Class filter' ((Has-Course (Course $A.Session '/courses?class_id=CL0001') 'C0000001') -and -not (Has-Course (Course $A.Session '/courses?class_id=CL0001') 'C0000002'))
    $Day=Sql "SELECT DATE(class_time) FROM lesson_info WHERE course_id='C0000001' LIMIT 1;"
    Check 'Class date filter' (Has-Course (Course $A.Session "/courses?day=$Day") 'C0000001')
    $BookId=Sql "SELECT book_id FROM course_info WHERE course_id='C0000001';"
    Check 'Textbook filter' ((Has-Course (Course $A.Session "/courses?book=$BookId") 'C0000001') -and -not (Has-Course (Course $A.Session "/courses?book=$BookId") 'C0000002'))
    $AT=Get-Token $AP;$TT=Get-Token $TP;$ST=Get-Token $SP
    Check 'Teacher course mutation denied' ((Post $T.Session $TT (New-CourseBody $FixtureCourse 'Denied')).Status -eq 403)
    Check 'Student course mutation denied' ((Post $S.Session $ST (New-CourseBody $FixtureCourse 'Denied')).Status -eq 403)
    Check 'Missing CSRF token rejected' ((Request $A.Session '/courses' 'Post' (New-CourseBody $FixtureCourse 'Denied')).Status -eq 403)
    $Invalid=New-CourseBody $FixtureCourse 'Invalid';$Invalid.period='0'
    Check 'Invalid hours rejected' ((Post $A.Session $AT $Invalid).Status -eq 400)
    $Invalid=New-CourseBody $FixtureCourse 'Invalid';$Invalid.book_id=$FixtureBook
    Check 'Unknown textbook rejected' ((Post $A.Session $AT $Invalid).Status -eq 404)
    $Book=@{action='bookCreate';book_id=$FixtureBook;book_name='Temporary textbook';price='12.34';publish_date='2026-01-02';publisher='Test publisher';publish_edition='First';page_count='100';remark='Temporary fixture'}
    $BadBook=$Book.Clone();$BadBook.price='-1'
    Check 'Negative textbook price rejected' ((Post $A.Session $AT $BadBook).Status -eq 400)
    Check 'Textbook creation' ((Post $A.Session $AT $Book).Status -eq 200 -and (Sql "SELECT price FROM book_info WHERE book_id='$FixtureBook';") -eq '12.34')
    Check 'Duplicate textbook rejected' ((Post $A.Session $AT $Book).Status -eq 409)
    $Book.action='bookUpdate';$Book.price='15.25';$Book.book_name='Updated temporary textbook'
    Check 'Textbook update' ((Post $A.Session $AT $Book).Status -eq 200 -and (Sql "SELECT price FROM book_info WHERE book_id='$FixtureBook';") -eq '15.25')
    $New=New-CourseBody $FixtureCourse 'Temporary course' $FixtureBook
    Check 'Course creation' ((Post $A.Session $AT $New).Status -eq 200 -and (Sql "SELECT book_id FROM course_info WHERE course_id='$FixtureCourse';") -eq $FixtureBook)
    Check 'Duplicate course rejected' ((Post $A.Session $AT $New).Status -eq 409)
    $New.action='courseUpdate';$New.course_name='Updated temporary course';$New.credit='3'
    Check 'Course update' ((Post $A.Session $AT $New).Status -eq 200 -and (Sql "SELECT credit FROM course_info WHERE course_id='$FixtureCourse';") -eq '3')
    Check 'Referenced textbook deletion denied' ((Post $A.Session $AT @{action='bookDelete';book_id=$FixtureBook}).Status -eq 409)
    $PageOK=$true
    foreach($Id in $FixtureCourses[1..4]){if((Post $A.Session $AT (New-CourseBody $Id 'Pagination fixture')).Status -ne 200){$PageOK=$false;break}}
    $Page1=Course $A.Session '/courses?page=1';$Page2=Course $A.Session '/courses?page=2'
    Check 'Six-row course pagination' ($PageOK -and (Count-Rows $Page1 'data-course-id="') -eq 6 -and (Count-Rows $Page2 'data-course-id="') -eq 1)
    $Lesson=New-LessonBody
    Check 'Teaching assignment creation and class count' ((Post $A.Session $AT $Lesson).Status -eq 200 -and (Sql "SELECT student_count FROM lesson_info WHERE course_id='$FixtureCourse';") -eq '2')
    Check 'Duplicate teaching assignment rejected' ((Post $A.Session $AT $Lesson).Status -eq 409)
    Check 'Assigned teacher sees new course' (Has-Course (Course $T.Session "/courses?q=$FixtureCourse") $FixtureCourse)
    Check 'Student sees new class course' (Has-Course (Course $S.Session "/courses?q=$FixtureCourse") $FixtureCourse)
    $Lesson.action='lessonUpdate';$Lesson.class_time=$ChangedTime
    Check 'Teaching assignment time update' ((Post $A.Session $AT $Lesson).Status -eq 200 -and (Sql "SELECT DATE_FORMAT(class_time,'%Y-%m-%dT%H:%i:%s') FROM lesson_info WHERE course_id='$FixtureCourse';") -eq $ChangedTime)
    $Lesson.old_class_time=$ChangedTime
    Check 'Student cross-class selection denied' ((Post $S.Session $ST @{action='select';course_id='C0000002'}).Status -eq 409)
    Check 'Student impersonation denied' ((Post $S.Session $ST @{action='select';course_id=$FixtureCourse;student_id='S20240002'}).Status -eq 403)
    Check 'Student self-selection' ((Post $S.Session $ST @{action='select';course_id=$FixtureCourse}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM course_selection WHERE student_id='S20240001' AND course_id='$FixtureCourse';") -eq '1')
    Check 'Duplicate course selection rejected' ((Post $S.Session $ST @{action='select';course_id=$FixtureCourse}).Status -eq 409)
    Check 'Administrator selection for second student' ((Post $A.Session $AT @{action='select';course_id=$FixtureCourse;student_id='S20240002'}).Status -eq 200)
    $Detail=Course $T.Session "/courses?id=$FixtureCourse"
    Check 'Teacher sees assigned class selection count' ((Count-Rows $Detail 'data-selected-student="') -eq 2)
    $Detail=Course $S.Session "/courses?id=$FixtureCourse"
    Check 'Student sees only own selection' ($Detail.Content.Contains('data-selected-student="S20240001"') -and -not $Detail.Content.Contains('data-selected-student="S20240002"'))
    Check 'Student selection does not change class size' ((Sql "SELECT student_count FROM lesson_info WHERE course_id='$FixtureCourse';") -eq '2')
    $Lesson.action='lessonDelete'
    Check 'Last selected teaching assignment protected' ((Post $A.Session $AT $Lesson).Status -eq 409)
    Check 'Referenced course deletion rejected' ((Post $A.Session $AT @{action='courseDelete';course_id=$FixtureCourse}).Status -eq 409)
    Check 'Student withdraws own selection' ((Post $S.Session $ST @{action='withdraw';course_id=$FixtureCourse}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM course_selection WHERE course_id='$FixtureCourse';") -eq '1')
    Check 'Administrator withdraws second selection' ((Post $A.Session $AT @{action='withdraw';course_id=$FixtureCourse;student_id='S20240002'}).Status -eq 200)
    Sql "INSERT INTO grade_info(student_id,course_id,score,transfer_date,remark) VALUES('S20240001','$FixtureCourse',80.00,CURRENT_TIMESTAMP,'Temporary course integrity fixture');" | Out-Null
    Check 'Last assignment supporting grades protected' ((Post $A.Session $AT $Lesson).Status -eq 409)
    Check 'Graded course deletion protected' ((Post $A.Session $AT @{action='courseDelete';course_id=$FixtureCourse}).Status -eq 409)
    Sql "DELETE FROM grade_info WHERE course_id='$FixtureCourse';" | Out-Null
    Check 'Teaching assignment deletion' ((Post $A.Session $AT $Lesson).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM lesson_info WHERE course_id='$FixtureCourse';") -eq '0')
    $Deleted=$true;foreach($Id in $FixtureCourses){if((Post $A.Session $AT @{action='courseDelete';course_id=$Id}).Status -ne 200){$Deleted=$false;break}}
    Check 'Unreferenced courses deleted' ($Deleted -and (Sql "SELECT COUNT(*) FROM course_info WHERE course_id IN ($Ids);") -eq '0')
    Check 'Unreferenced textbook deleted' ((Post $A.Session $AT @{action='bookDelete';book_id=$FixtureBook}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM book_info WHERE book_id='$FixtureBook';") -eq '0')
    $RunOK=$true
} catch {Write-Host "[ERROR] Course test stopped at line $($_.InvocationInfo.ScriptLineNumber).";Write-Host "Error type: $($_.Exception.GetType().FullName)"}
finally {
    if($FixtureReady){try{
        Sql "DELETE FROM grade_info WHERE course_id IN ($Ids); DELETE FROM course_selection WHERE course_id IN ($Ids); DELETE FROM lesson_info WHERE course_id IN ($Ids); DELETE FROM course_info WHERE course_id IN ($Ids); DELETE FROM book_info WHERE book_id='$FixtureBook';" | Out-Null
        $CleanupOK=((Snapshot) -ceq $Before)
        if($CleanupOK){Write-Host '[PASS] Temporary fixture cleanup and baseline comparison completed.'}else{Write-Host '[ERROR] Database baseline differs after cleanup.'}
    }catch{$CleanupOK=$false;Write-Host '[ERROR] Fixture cleanup failed.'}}
    foreach($File in $script:ImageFiles){Remove-Item -LiteralPath $File -Force -ErrorAction SilentlyContinue}
}
$script:Total++
if($FixtureReady -and $CleanupOK){$script:Passed++;Write-Host '[PASS] Original data preserved'}else{Write-Host '[FAIL] Original data preservation could not be verified'}
Write-Host "Total Tests: $script:Total"
Write-Host "Passed: $script:Passed"
Write-Host "Failed: $($script:Total-$script:Passed)"
if($RunOK -and $CleanupOK -and $script:Total -eq $script:Passed){Write-Host 'OVERALL RESULT: PASS';exit 0}
Write-Host 'OVERALL RESULT: FAIL';exit 1

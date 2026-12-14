$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object 'System.Collections.Generic.List[string]'
$FixtureCollege = 'QC' + [guid]::NewGuid().ToString('N').Substring(0,8).ToUpperInvariant()
$FixtureMajor = 'QM' + [guid]::NewGuid().ToString('N').Substring(0,6).ToUpperInvariant()
$FixtureClasses = @(1..5 | ForEach-Object { 'Q' + [guid]::NewGuid().ToString('N').Substring(0,5).ToUpperInvariant() })
$ClassOne = $FixtureClasses[0]
$ClassTwo = $FixtureClasses[1]
$Ids = ($FixtureClasses | ForEach-Object { "'$_'" }) -join ','
$FixtureStudent = 'QC' + [guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant()
$FixtureReady = $false
$RunOK = $false
$CleanupOK = $false
$Before = $null
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'A class information test failed.' }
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
        Write-Host "Class page marker: $($Page.Content -match 'id="class-panel"')"
        Write-Host "Login page marker: $($Page.Content -match 'id="login-panel"')"
        throw 'Form security token was not found.'
    }
    return $Match.Groups[1].Value
}
function Read-Captcha($Session) {
    $ImageFile = Join-Path ([IO.Path]::GetTempPath()) ('sims-class-captcha-'+[guid]::NewGuid().ToString('N')+'.png')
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
    Sql 'SELECT * FROM college_info ORDER BY college_id; SELECT * FROM major_info ORDER BY major_id; SELECT * FROM class_info ORDER BY class_id; SELECT * FROM student_info ORDER BY student_id; SELECT * FROM teacher_info ORDER BY teacher_id; SELECT * FROM lesson_info ORDER BY teacher_id,course_id,class_time,class_id; SELECT * FROM dormitory_info ORDER BY dormitory_id; SELECT * FROM grade_info ORDER BY student_id,course_id; SELECT * FROM course_selection ORDER BY student_id,course_id; SELECT * FROM grade_request ORDER BY request_id; SELECT account_id,username,role_id,enabled,SHA2(password_hash,256) FROM user_account ORDER BY account_id;'
}
function Count-Mismatches {
    Sql 'SELECT (SELECT COUNT(*) FROM college_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id) OR teacher_count<>(SELECT COUNT(*) FROM teacher_info t WHERE t.college_id=c.college_id))+(SELECT COUNT(*) FROM major_info m WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id))+(SELECT COUNT(*) FROM class_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id))+(SELECT COUNT(*) FROM lesson_info l WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id))+(SELECT COUNT(*) FROM dormitory_info d WHERE resident_count<>(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id));'
}
function Class-Page($Session,[string]$Path='/classes') { Request $Session $Path }
function Has-Class($Page,[string]$Id) { return $Page.Content.Contains(('data-class-id="'+$Id+'"')) }
function Has-Member($Page,[string]$Id) { return $Page.Content.Contains(('data-member-id="'+$Id+'"')) }
function Post-Class($Session,$Token,$Body) { $Body['csrfToken']=$Token; Request $Session '/classes' 'Post' $Body }
function Class-Body([string]$Action,[string]$Id,[string]$Major,[string]$Name) { return @{action=$Action;class_id=$Id;major_id=$Major;class_name=$Name;remark='Temporary class fixture'} }
function Student-Body([string]$Action,[string]$Class,$Token) { return @{action=$Action;student_id=$FixtureStudent;student_name='Temporary Class Member';class_id=$Class;dormitory_id='';csrfToken=$Token;remark='Temporary class fixture';enrollment_date='2024-09-01'} }
try {
    $Before=Snapshot
    if(@($FixtureClasses | Select-Object -Unique).Count -ne 5 -or (Sql "SELECT COUNT(*) FROM college_info WHERE college_id='$FixtureCollege';") -ne '0' -or (Sql "SELECT COUNT(*) FROM major_info WHERE major_id='$FixtureMajor';") -ne '0' -or (Sql "SELECT COUNT(*) FROM class_info WHERE class_id IN ($Ids);") -ne '0' -or (Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$FixtureStudent';") -ne '0'){throw 'Fixture identifier collision.'}
    $FixtureReady=$true
    Check 'Initial organization counts consistent' ((Count-Mismatches) -eq '0' -and (Sql 'SELECT COUNT(*) FROM class_info;') -eq '2')
    $Anon=New-Object Microsoft.PowerShell.Commands.WebRequestSession
    Check 'Anonymous class access redirected' ((Class-Page $Anon).Content -match 'id="login-panel"')
    $A=Login 'admin';$T=Login 'T20240001';$S=Login 'S20240001'
    Check 'Class menu visible to authorized roles' ($A.Page.Content -match 'id="class-information-link"' -and $T.Page.Content -match 'id="class-information-link"' -and $S.Page.Content -match 'id="class-information-link"')
    $AP=Class-Page $A.Session;$TP=Class-Page $T.Session;$SP=Class-Page $S.Session
    Check 'Administrator class list' ($AP.Status -eq 200 -and (Has-Class $AP 'CL0001') -and (Has-Class $AP 'CL0002') -and $AP.Content -match 'id="class-editor"')
    Check 'Teacher assigned class list' ($TP.Status -eq 200 -and (Has-Class $TP 'CL0001') -and -not (Has-Class $TP 'CL0002') -and $TP.Content -notmatch 'id="class-editor"')
    Check 'Student own class list' ($SP.Status -eq 200 -and (Has-Class $SP 'CL0001') -and -not (Has-Class $SP 'CL0002') -and $SP.Content -notmatch 'id="class-editor"')
    Check 'Protected page cache control' ($AP.Headers['Cache-Control'] -match 'no-store')
    Check 'Teacher other-class detail denied' ((Class-Page $T.Session '/classes?id=CL0002').Status -eq 404)
    Check 'Student other-class detail denied' ((Class-Page $S.Session '/classes?id=CL0002').Status -eq 404)
    $TD=Class-Page $T.Session '/classes?id=CL0001';$SD=Class-Page $S.Session '/classes?id=CL0001'
    Check 'Teacher assigned roster and teaching record' ((Has-Member $TD 'S20240001') -and (Has-Member $TD 'S20240002') -and $TD.Content -match 'data-lesson-teacher="T20240001"')
    Check 'Student roster exposes own record only' ((Has-Member $SD 'S20240001') -and -not (Has-Member $SD 'S20240002') -and $SD.Content -match 'data-lesson-teacher="T20240001"')
    $P=Class-Page $A.Session '/classes?q=Computer%20Science'
    Check 'Class name and major search' ((Has-Class $P 'CL0001') -and -not (Has-Class $P 'CL0002'))
    $P=Class-Page $A.Session '/classes?q=CL0002'
    Check 'Class identifier search' ((Has-Class $P 'CL0002') -and -not (Has-Class $P 'CL0001'))
    Check 'College filter' (Has-Class (Class-Page $A.Session '/classes?college_id=CO001') 'CL0001')
    Check 'Major filter' ((Has-Class (Class-Page $A.Session '/classes?major_id=MJ000002') 'CL0002') -and -not (Has-Class (Class-Page $A.Session '/classes?major_id=MJ000002') 'CL0001'))
    Check 'Student identifier filter' ((Has-Class (Class-Page $A.Session '/classes?student_id=S20240003') 'CL0002') -and -not (Has-Class (Class-Page $A.Session '/classes?student_id=S20240003') 'CL0001'))
    Check 'Student cannot probe classmates' (-not (Has-Class (Class-Page $S.Session '/classes?student_id=S20240002') 'CL0001'))
    Check 'Literal wildcard search' (-not (Has-Class (Class-Page $A.Session '/classes?q=%25') 'CL0001'))
    $AT=Get-Token $AP;$TT=Get-Token $TP;$ST=Get-Token $SP
    Check 'Teacher mutation denied' ((Post-Class $T.Session $TT @{action='classDelete';class_id='CL0001'}).Status -eq 403)
    Check 'Student mutation denied' ((Post-Class $S.Session $ST @{action='classDelete';class_id='CL0001'}).Status -eq 403)
    Check 'Missing CSRF rejected' ((Request $A.Session '/classes' 'Post' @{action='classDelete';class_id='CL0001'}).Status -eq 403)
    Check 'Required class name rejected' ((Post-Class $A.Session $AT (Class-Body 'classCreate' $ClassOne 'MJ000001' '')).Status -eq 400)
    Check 'Unknown major rejected' ((Post-Class $A.Session $AT (Class-Body 'classCreate' $ClassOne $FixtureMajor 'Temporary')).Status -eq 400)
    Check 'Referenced class protected' ((Post-Class $A.Session $AT @{action='classDelete';class_id='CL0001'}).Status -eq 409)
    Check 'Referenced major protected' ((Post-Class $A.Session $AT @{action='majorDelete';major_id='MJ000001'}).Status -eq 409)
    Check 'Referenced college protected' ((Post-Class $A.Session $AT @{action='collegeDelete';college_id='CO001'}).Status -eq 409)
    $College=@{action='collegeCreate';college_id=$FixtureCollege;college_name='Temporary College';college_type='Test';university_name='Demonstration University';college_address='Test';remark='Fixture'}
    Check 'College creation and zero derived counts' ((Post-Class $A.Session $AT $College).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM college_info WHERE college_id='$FixtureCollege' AND student_count=0 AND teacher_count=0;") -eq '1')
    Check 'Duplicate college rejected' ((Post-Class $A.Session $AT $College).Status -eq 409)
    $College.action='collegeUpdate';$College.college_name='Updated Temporary College'
    Check 'College modification' ((Post-Class $A.Session $AT $College).Status -eq 200 -and (Sql "SELECT college_name FROM college_info WHERE college_id='$FixtureCollege';") -eq 'Updated Temporary College')
    $Major=@{action='majorCreate';major_id=$FixtureMajor;major_name='Temporary Major';major_type='Test';college_id=$FixtureCollege;remark='Fixture'}
    Check 'Major creation' ((Post-Class $A.Session $AT $Major).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM major_info WHERE major_id='$FixtureMajor' AND college_id='$FixtureCollege' AND student_count=0;") -eq '1')
    Check 'Duplicate major rejected' ((Post-Class $A.Session $AT $Major).Status -eq 409)
    $Major.action='majorUpdate';$Major.major_name='Updated Temporary Major'
    Check 'Major modification' ((Post-Class $A.Session $AT $Major).Status -eq 200 -and (Sql "SELECT major_name FROM major_info WHERE major_id='$FixtureMajor';") -eq 'Updated Temporary Major')
    $CreateOK=$true
    foreach($Id in $FixtureClasses){if((Post-Class $A.Session $AT (Class-Body 'classCreate' $Id $FixtureMajor 'Temporary Class')).Status -ne 200){$CreateOK=$false;break}}
    Check 'Class creation and derived college' ($CreateOK -and (Sql "SELECT COUNT(*) FROM class_info WHERE class_id IN ($Ids) AND college_id='$FixtureCollege' AND major_id='$FixtureMajor' AND student_count=0;") -eq '5')
    Check 'Duplicate class rejected' ((Post-Class $A.Session $AT (Class-Body 'classCreate' $ClassOne $FixtureMajor 'Temporary')).Status -eq 409)
    $P1=Class-Page $A.Session '/classes?page=1';$P2=Class-Page $A.Session '/classes?page=2'
    Check 'Six-row pagination' ([regex]::Matches($P1.Content,'data-class-id="').Count -eq 6 -and [regex]::Matches($P2.Content,'data-class-id="').Count -eq 1)
    Check 'Class modification' ((Post-Class $A.Session $AT (Class-Body 'classUpdate' $ClassOne $FixtureMajor 'Updated Temporary Class')).Status -eq 200 -and (Sql "SELECT class_name FROM class_info WHERE class_id='$ClassOne';") -eq 'Updated Temporary Class')
    Check 'Occupied class cannot change major' ((Post-Class $A.Session $AT (Class-Body 'classUpdate' 'CL0001' 'MJ000002' 'Computer Science Class 2024')).Status -eq 409)
    Check 'Referenced major cannot change college' ((Post-Class $A.Session $AT @{action='majorUpdate';major_id=$FixtureMajor;college_id='CO001';major_name='Updated Temporary Major'}).Status -eq 409)
    Check 'Temporary student added to new class' ((Request $A.Session '/students' 'Post' (Student-Body 'create' $ClassOne $AT)).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$FixtureStudent' AND class_id='$ClassOne' AND major_id='$FixtureMajor' AND college_id='$FixtureCollege';") -eq '1')
    Check 'Derived counts updated after student creation' ((Count-Mismatches) -eq '0' -and (Sql "SELECT student_count FROM class_info WHERE class_id='$ClassOne';") -eq '1')
    Check 'Class roster includes new member' (Has-Member (Class-Page $A.Session "/classes?id=$ClassOne") $FixtureStudent)
    Check 'Class with members cannot be deleted' ((Post-Class $A.Session $AT @{action='classDelete';class_id=$ClassOne}).Status -eq 409)
    Check 'Student transfer through existing profile editor' ((Request $A.Session '/students' 'Post' (Student-Body 'update' $ClassTwo $AT)).Status -eq 200 -and (Sql "SELECT class_id FROM student_info WHERE student_id='$FixtureStudent';") -eq $ClassTwo)
    Check 'Derived counts updated after transfer' ((Count-Mismatches) -eq '0' -and (Sql "SELECT student_count FROM class_info WHERE class_id='$ClassOne';") -eq '0' -and (Sql "SELECT student_count FROM class_info WHERE class_id='$ClassTwo';") -eq '1')
    Sql "INSERT INTO lesson_info(teacher_id,course_id,class_time,class_id,student_count,remark) VALUES('T20240001','C0000001','2026-12-21 10:00:00','$ClassOne',0,'Temporary class fixture');" | Out-Null
    Check 'Teacher sees newly assigned class' (Has-Class (Class-Page $T.Session "/classes?q=$ClassOne") $ClassOne)
    Check 'Empty class with teaching assignment protected' ((Post-Class $A.Session $AT @{action='classDelete';class_id=$ClassOne}).Status -eq 409)
    Sql "DELETE FROM lesson_info WHERE class_id='$ClassOne';" | Out-Null
    Check 'Teacher loses access after assignment removal' ((Class-Page $T.Session "/classes?id=$ClassOne").Status -eq 404)
    Check 'Temporary student deleted' ((Request $A.Session '/students' 'Post' @{action='delete';student_id=$FixtureStudent;csrfToken=$AT}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$FixtureStudent';") -eq '0' -and (Count-Mismatches) -eq '0')
    $DeleteOK=$true
    foreach($Id in $FixtureClasses){if((Post-Class $A.Session $AT @{action='classDelete';class_id=$Id}).Status -ne 200){$DeleteOK=$false;break}}
    Check 'Empty classes deleted' ($DeleteOK -and (Sql "SELECT COUNT(*) FROM class_info WHERE class_id IN ($Ids);") -eq '0')
    Check 'Unreferenced major deleted' ((Post-Class $A.Session $AT @{action='majorDelete';major_id=$FixtureMajor}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM major_info WHERE major_id='$FixtureMajor';") -eq '0')
    Check 'Unreferenced college deleted' ((Post-Class $A.Session $AT @{action='collegeDelete';college_id=$FixtureCollege}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM college_info WHERE college_id='$FixtureCollege';") -eq '0')
    $RunOK=$true
} catch {Write-Host "[ERROR] Class test stopped at line $($_.InvocationInfo.ScriptLineNumber).";Write-Host "Error type: $($_.Exception.GetType().FullName)"}
finally {
    if($FixtureReady){try{
        # Remove only the identifiers reserved by this run; leave original records untouched.
        Sql "START TRANSACTION; DELETE FROM lesson_info WHERE class_id IN ($Ids); DELETE FROM student_info WHERE student_id='$FixtureStudent'; DELETE FROM class_info WHERE class_id IN ($Ids); DELETE FROM major_info WHERE major_id='$FixtureMajor'; DELETE FROM college_info WHERE college_id='$FixtureCollege'; COMMIT;" | Out-Null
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

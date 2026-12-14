$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object 'System.Collections.Generic.List[string]'
$FixtureIds = @(1..3 | ForEach-Object { 'UT' + [guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant() })
$Before = $null
$CleanupOK = $true
$RunOK = $false
$FixtureReady = $false
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'A student information test failed.' }
}
function Sql([string]$Query) {
    $Result = & $Mysql --login-path=sims-local --protocol=TCP --ssl-mode=REQUIRED --batch --skip-force --skip-column-names -D sims -e $Query
    if ($LASTEXITCODE -ne 0) { throw 'Database verification command failed.' }
    return ($Result -join "`n")
}
function Snapshot {
    Sql 'SELECT * FROM student_info ORDER BY student_id; SELECT college_id,student_count FROM college_info ORDER BY college_id; SELECT major_id,student_count FROM major_info ORDER BY major_id; SELECT class_id,student_count FROM class_info ORDER BY class_id; SELECT dormitory_id,resident_count FROM dormitory_info ORDER BY dormitory_id; SELECT teacher_id,course_id,class_time,class_id,student_count FROM lesson_info ORDER BY teacher_id,course_id,class_time,class_id; SELECT account_id,username,role_id,enabled,SHA2(password_hash,256) FROM user_account ORDER BY account_id;'
}
function Get-Token($Page) {
    $Match = [regex]::Match([string]$Page.Content,'name="csrfToken"\s+value="([A-Za-z0-9_-]{43})"')
    if (-not $Match.Success) {
        Write-Host "[ERROR] Form security token not found. HTTP status: $($Page.Status)"
        Write-Host "Student page marker: $($Page.Content -match 'id="student-panel"')"
        Write-Host "Login page marker: $($Page.Content -match 'id="login-panel"')"
        throw 'Form security token was not found.'
    }
    return $Match.Groups[1].Value
}
function Read-Captcha($Session) {
    $ImageFile = Join-Path ([IO.Path]::GetTempPath()) ('sims-student-captcha-'+[guid]::NewGuid().ToString('N')+'.png')
    $script:ImageFiles.Add($ImageFile)
    Invoke-WebRequest -Uri "$BaseUrl/captcha" -WebSession $Session -UseBasicParsing -TimeoutSec 30 -OutFile $ImageFile
    Start-Process -FilePath $ImageFile
    $Code = Read-Host 'Enter the four characters in the verification image (not a password)'
    if ($Code -notmatch '^[A-Za-z0-9]{4}$') { throw 'Expected four alphanumeric characters.' }
    return $Code
}
function Request($Session,[string]$Path,[string]$Method='Get',$Body=$null) {
    $Params = @{ Uri="$BaseUrl$Path"; Method=$Method; WebSession=$Session; UseBasicParsing=$true; TimeoutSec=30; ErrorAction='Stop' }
    if ($null -ne $Body) { $Params.Body=$Body }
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
function Has-Student($Page,[string]$Id) { return $Page.Content.Contains(('data-student-id="'+$Id+'"')) }
function Record-Body([string]$Id,[string]$Name,[string]$Class,[string]$Dorm,[string]$Token,[string]$Action) {
    return @{action=$Action;student_id=$Id;student_name=$Name;class_id=$Class;dormitory_id=$Dorm;csrfToken=$Token;remark='Temporary integration fixture';enrollment_date='2024-09-01'}
}
function Count-Mismatches {
    Sql 'SELECT (SELECT COUNT(*) FROM college_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id))+(SELECT COUNT(*) FROM major_info m WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id))+(SELECT COUNT(*) FROM class_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id))+(SELECT COUNT(*) FROM dormitory_info d WHERE resident_count<>(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id))+(SELECT COUNT(*) FROM lesson_info l WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id));'
}
try {
    $Before=Snapshot
    $Ids=($FixtureIds | ForEach-Object { "'$_'" }) -join ','
    if ((Sql "SELECT COUNT(*) FROM student_info WHERE student_id IN ($Ids);") -ne '0') {throw 'Fixture identifier collision.'}
    $FixtureReady=$true
    Check 'Initial student counts consistent' ((Count-Mismatches) -eq '0' -and (Sql 'SELECT COUNT(*) FROM student_info;') -eq '4')
    $Anon=Request (New-Object Microsoft.PowerShell.Commands.WebRequestSession) '/students'
    Check 'Anonymous access redirected' ($Anon.Status -eq 200 -and $Anon.Content -match 'id="login-panel"')
    $Admin=Login 'admin'; $Teacher=Login 'T20240001'; $Student=Login 'S20240001'
    Check 'Student menu visible to all authorized roles' ($Admin.Page.Content -match 'id="student-information-link"' -and $Teacher.Page.Content -match 'id="student-information-link"' -and $Student.Page.Content -match 'id="student-information-link"')
    $Page=Request $Admin.Session '/students'
    Write-Host "[INFO] Administrator student page HTTP status: $($Page.Status)"
    Write-Host "[INFO] Student page marker: $($Page.Content -match 'id="student-panel"')"
    Write-Host "[INFO] Login page marker: $($Page.Content -match 'id="login-panel"')"
    Check 'Administrator student list' ($Page.Status -eq 200 -and (Has-Student $Page 'S20240001') -and (Has-Student $Page 'S20240004') -and $Page.Content -match 'id="student-editor"')
    $Token=Get-Token $Page
    Check 'Protected page cache control' ($Page.Headers['Cache-Control'] -match 'no-store')
    $Page=Request $Admin.Session '/students?q=S20240002'
    Check 'Search by student ID' ((Has-Student $Page 'S20240002') -and -not (Has-Student $Page 'S20240001'))
    $Page=Request $Admin.Session '/students?q=Demo%20Student%20Three'
    Check 'Search by student name' ((Has-Student $Page 'S20240003') -and -not (Has-Student $Page 'S20240001'))
    $Page=Request $Admin.Session '/students?class_id=CL0001'
    Check 'Search by class' ((Has-Student $Page 'S20240001') -and -not (Has-Student $Page 'S20240003'))
    $Page=Request $Admin.Session '/students?q=%25'
    Check 'Literal wildcard search' ($Page.Content -match 'No matching student records')
    $Page=Request $Teacher.Session '/students'
    Check 'Teacher assigned class scope' ((Has-Student $Page 'S20240001') -and (Has-Student $Page 'S20240002') -and -not (Has-Student $Page 'S20240003') -and $Page.Content -notmatch 'id="student-editor"')
    Check 'Teacher cross-class detail denied' ((Request $Teacher.Session '/students?id=S20240003').Status -eq 404)
    $Page=Request $Student.Session '/students'
    Check 'Student self-only list' ((Has-Student $Page 'S20240001') -and -not (Has-Student $Page 'S20240002') -and $Page.Content -notmatch 'id="student-editor"')
    Check 'Student cross-account detail denied' ((Request $Student.Session '/students?id=S20240002').Status -eq 404)
    Check 'Own profile detail' ((Request $Student.Session '/students?id=S20240001').Content -match 'id="student-detail"')
    Check 'Teacher mutation denied' ((Request $Teacher.Session '/students' 'Post' @{action='delete';student_id='S20240001';csrfToken=(Get-Token $Teacher.Page)}).Status -eq 403)
    Check 'Student mutation denied' ((Request $Student.Session '/students' 'Post' @{action='delete';student_id='S20240001';csrfToken=(Get-Token $Student.Page)}).Status -eq 403)
    Check 'CSRF mutation denied' ((Request $Admin.Session '/students' 'Post' @{action='delete';student_id='S20240001'}).Status -eq 403)
    Check 'Referenced student deletion rejected' ((Request $Admin.Session '/students' 'Post' @{action='delete';student_id='S20240001';csrfToken=$Token}).Status -eq 409)
    $Body=Record-Body $FixtureIds[0] '' 'CL0001' 'D0001' $Token 'create'
    Check 'Missing name rejected' ((Request $Admin.Session '/students' 'Post' $Body).Status -eq 400)
    $Body=Record-Body $FixtureIds[0] 'Temporary Student' 'INVALID' 'D0001' $Token 'create'
    Check 'Invalid class rejected' ((Request $Admin.Session '/students' 'Post' $Body).Status -eq 400)
    foreach ($Id in $FixtureIds) {
        $Body=Record-Body $Id 'Temporary Student' 'CL0001' 'D0001' $Token 'create'
        $Result=Request $Admin.Session '/students' 'Post' $Body
        if ($Result.Status -ne 200 -or $Result.Content -notmatch 'id="student-success"') {throw 'Student creation did not complete.'}
    }
    Check 'Create student profiles' ((Sql "SELECT COUNT(*) FROM student_info WHERE student_id IN ($Ids);") -eq '3')
    Check 'Derived counts updated after creation' ((Count-Mismatches) -eq '0')
    $Page1=Request $Admin.Session '/students?page=1';$Page2=Request $Admin.Session '/students?page=2'
    Check 'Six-row pagination' ([regex]::Matches($Page1.Content,'data-student-id="').Count -eq 6 -and [regex]::Matches($Page2.Content,'data-student-id="').Count -eq 1 -and $Page2.Content -match 'Page 2 of 2')
    $Body=Record-Body $FixtureIds[0] 'Duplicate' 'CL0001' 'D0001' $Token 'create'
    Check 'Duplicate student rejected' ((Request $Admin.Session '/students' 'Post' $Body).Status -eq 409)
    $Body=Record-Body $FixtureIds[0] 'Updated Temporary Student' 'CL0002' 'D0002' $Token 'update'
    $Result=Request $Admin.Session '/students' 'Post' $Body
    Check 'Update name and organization' ($Result.Status -eq 200 -and (Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$($FixtureIds[0])' AND student_name='Updated Temporary Student' AND class_id='CL0002' AND college_id='CO002' AND major_id='MJ000002' AND dormitory_id='D0002';") -eq '1')
    Check 'Derived counts updated after transfer' ((Count-Mismatches) -eq '0')
    Check 'Teacher scope follows transfer' ((Request $Teacher.Session "/students?id=$($FixtureIds[0])").Status -eq 404)
    foreach ($Id in $FixtureIds) {
        $Result=Request $Admin.Session '/students' 'Post' @{action='delete';student_id=$Id;csrfToken=$Token}
        if ($Result.Status -ne 200 -or $Result.Content -notmatch 'id="student-success"') {throw 'Student deletion did not complete.'}
    }
    Check 'Delete temporary profiles' ((Sql "SELECT COUNT(*) FROM student_info WHERE student_id IN ($Ids);") -eq '0')
    Check 'Derived counts restored after deletion' ((Count-Mismatches) -eq '0')
    Check 'Original data preserved' ((Snapshot) -ceq $Before)
    $RunOK=$true
} catch {
    Write-Host "[ERROR] Test stopped at line $($_.InvocationInfo.ScriptLineNumber)."
    Write-Host "Error type: $($_.Exception.GetType().FullName)"
} finally {
    if ($FixtureReady) {
        try {
            if ((Sql "SELECT COUNT(*) FROM student_info WHERE student_id IN ($Ids);") -ne '0') {
                $null=Sql "START TRANSACTION; DELETE FROM student_info WHERE student_id IN ($Ids); UPDATE college_info c SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id); UPDATE major_info m SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id); UPDATE class_info c SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id); UPDATE dormitory_info d SET resident_count=(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id); UPDATE lesson_info l SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id); COMMIT;"
            }
            if ((Snapshot) -cne $Before) {throw 'Original data differs from the baseline.'}
            Write-Host '[PASS] Temporary fixture cleanup and baseline comparison completed.'
        } catch {$CleanupOK=$false;Write-Host '[ERROR] Cleanup or baseline comparison failed. Do not rerun until reviewed.'}
    }
    foreach ($ImageFile in $script:ImageFiles) {Remove-Item -LiteralPath $ImageFile -Force -ErrorAction SilentlyContinue}
}
Write-Host "Total Tests: $script:Total"
Write-Host "Passed: $script:Passed"
Write-Host "Failed: $($script:Total-$script:Passed)"
if (-not $RunOK -or -not $CleanupOK -or $script:Total -ne 30 -or $script:Passed -ne 30) {Write-Host 'OVERALL RESULT: FAIL';exit 1}
Write-Host 'OVERALL RESULT: PASS'
exit 0

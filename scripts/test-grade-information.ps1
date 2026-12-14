$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object 'System.Collections.Generic.List[string]'
$FixtureCourse = 'G' + [guid]::NewGuid().ToString('N').Substring(0,7).ToUpperInvariant()
$SecondCourse = 'H' + [guid]::NewGuid().ToString('N').Substring(0,7).ToUpperInvariant()
$Before = $null
$FixtureReady = $false
$RunOK = $false
$CleanupOK = $true
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'A grade information test failed.' }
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
        Write-Host "Grade page marker: $($Page.Content -match 'id="grade-panel"')"
        Write-Host "Login page marker: $($Page.Content -match 'id="login-panel"')"
        throw 'Form security token was not found.'
    }
    return $Match.Groups[1].Value
}
function Read-Captcha($Session) {
    $ImageFile = Join-Path ([IO.Path]::GetTempPath()) ('sims-grade-captcha-'+[guid]::NewGuid().ToString('N')+'.png')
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
    Sql 'SELECT * FROM grade_info ORDER BY student_id,course_id; SELECT * FROM grade_request ORDER BY request_id; SELECT * FROM course_info ORDER BY course_id; SELECT * FROM lesson_info ORDER BY teacher_id,course_id,class_id,class_time; SELECT student_id,class_id FROM student_info ORDER BY student_id; SELECT account_id,username,enabled,SHA2(password_hash,256) FROM user_account ORDER BY account_id;'
}
function Grade($Session,[string]$Path='/grades') { Request $Session $Path }
function Has-Grade($Page,[string]$Student,[string]$Course) {
    return $Page.Content.Contains(('data-student-id="'+$Student+'" data-course-id="'+$Course+'"'))
}
function Post($Session,$Body) { Request $Session '/grades' 'Post' $Body }
function CurrentScore([string]$Student,[string]$Course) { Sql "SELECT score FROM grade_info WHERE student_id='$Student' AND course_id='$Course';" }
function Import-Workbook($Session,[string]$Token,[string]$Course,[string]$Score='89.25',[string]$ExtraCourse='') {
    Add-Type -AssemblyName System.IO.Compression
    $Memory=New-Object System.IO.MemoryStream
    $Zip=[System.IO.Compression.ZipArchive]::new($Memory,[System.IO.Compression.ZipArchiveMode]::Create,$true)
    $Extra=''
    if($ExtraCourse){$Extra='<row r="3"><c r="A3" t="inlineStr"><is><t>S20240002</t></is></c><c r="B3" t="inlineStr"><is><t>'+$ExtraCourse+'</t></is></c><c r="C3"><v>91</v></c><c r="D3" t="inlineStr"><is><t>Temporary workbook</t></is></c></row>'}
    $Sheet = @"
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>student_id</t></is></c><c r="B1" t="inlineStr"><is><t>course_id</t></is></c><c r="C1" t="inlineStr"><is><t>score</t></is></c><c r="D1" t="inlineStr"><is><t>remark</t></is></c></row><row r="2"><c r="A2" t="inlineStr"><is><t>S20240002</t></is></c><c r="B2" t="inlineStr"><is><t>$Course</t></is></c><c r="C2"><v>$Score</v></c><c r="D2" t="inlineStr"><is><t>Temporary workbook</t></is></c></row>$Extra</sheetData></worksheet>
"@
    $Parts = @{
      'xl/workbook.xml' = '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Grades" sheetId="1" r:id="rId1"/></sheets></workbook>'
      'xl/_rels/workbook.xml.rels' = '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>'
      'xl/worksheets/sheet1.xml' = $Sheet
      '[Content_Types].xml' = '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>'
      '_rels/.rels' = '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>'
    }
    foreach($Part in $Parts.GetEnumerator()) {
        $Entry=$Zip.CreateEntry($Part.Key);$Stream=$Entry.Open();$Bytes=[Text.Encoding]::UTF8.GetBytes($Part.Value);$Stream.Write($Bytes,0,$Bytes.Length);$Stream.Dispose()
    }
    $Zip.Dispose();$Workbook=$Memory.ToArray();$Memory.Dispose()
    $Boundary='SIMS'+[guid]::NewGuid().ToString('N');$NL="`r`n"
    $Header="--$Boundary$NL"+'Content-Disposition: form-data; name="csrfToken"'+$NL+$NL+$Token+$NL+"--$Boundary$NL"+'Content-Disposition: form-data; name="action"'+$NL+$NL+'import'+$NL+"--$Boundary$NL"+'Content-Disposition: form-data; name="workbook"; filename="grades.xlsx"'+$NL+'Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'+$NL+$NL
    $Payload=New-Object System.IO.MemoryStream
    $Bytes=[Text.Encoding]::ASCII.GetBytes($Header);$Payload.Write($Bytes,0,$Bytes.Length);$Payload.Write($Workbook,0,$Workbook.Length);$Bytes=[Text.Encoding]::ASCII.GetBytes("$NL--$Boundary--$NL");$Payload.Write($Bytes,0,$Bytes.Length)
    try { $R=Invoke-WebRequest -Uri "$BaseUrl/grades" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -ContentType "multipart/form-data; boundary=$Boundary" -Body ($Payload.ToArray());return [int]$R.StatusCode }
    catch {if ($null -eq $_.Exception.Response){throw};return [int]$_.Exception.Response.StatusCode} finally {$Payload.Dispose()}
}
try {
    $Before=Snapshot
    $Ids="'$FixtureCourse','$SecondCourse'"
    if((Sql "SELECT COUNT(*) FROM course_info WHERE course_id IN ($Ids);") -ne '0' -or (Sql "SELECT COUNT(*) FROM grade_request WHERE course_id IN ($Ids);") -ne '0'){throw 'Fixture identifier collision.'}
    $FixtureReady=$true
    Check 'Initial grade records available' ((Sql 'SELECT COUNT(*) FROM grade_info;') -eq '4')
    Check 'Anonymous grade access redirected' ((Grade (New-Object Microsoft.PowerShell.Commands.WebRequestSession)).Content -match 'id="login-panel"')
    $Admin=Login 'admin';$Teacher=Login 'T20240001';$OtherTeacher=Login 'T20240002';$Student=Login 'S20240001'
    Check 'Grade menu visible' ($Admin.Page.Content -match 'id="grade-information-link"' -and $Teacher.Page.Content -match 'id="grade-information-link"' -and $Student.Page.Content -match 'id="grade-information-link"')
    $AP=Grade $Admin.Session;$TP=Grade $Teacher.Session;$SP=Grade $Student.Session;$AT=Get-Token $AP;$TT=Get-Token $TP;$ST=Get-Token $SP;$OT=Get-Token (Grade $OtherTeacher.Session)
    Check 'Administrator grade list' ((Has-Grade $AP 'S20240001' 'C0000001') -and (Has-Grade $AP 'S20240004' 'C0000002'))
    Check 'Teacher assigned grade scope' ((Has-Grade $TP 'S20240001' 'C0000001') -and -not (Has-Grade $TP 'S20240003' 'C0000002'))
    Check 'Student own grade scope' ((Has-Grade $SP 'S20240001' 'C0000001') -and -not (Has-Grade $SP 'S20240002' 'C0000001'))
    Check 'Protected page cache' ($AP.Headers['Cache-Control'] -match 'no-store')
    Check 'Student ID filter' ((Has-Grade (Grade $Admin.Session '/grades?student_id=S20240002') 'S20240002' 'C0000001') -and -not (Has-Grade (Grade $Admin.Session '/grades?student_id=S20240002') 'S20240001' 'C0000001'))
    Check 'Class filter' (-not (Has-Grade (Grade $Admin.Session '/grades?class_id=CL0001') 'S20240003' 'C0000002'))
    Check 'Academic term filter' ((Has-Grade (Grade $Admin.Session '/grades?term=2024-1') 'S20240001' 'C0000001') -and (Grade $Admin.Session '/grades?term=2024-2').Content -match 'No matching grade records')
    Check 'Student grade entry denied' ((Post $Student.Session @{action='create';csrfToken=$ST;student_id='S20240001';course_id='C0000001';score='90'}).Status -eq 403)
    Check 'CSRF mutation denied' ((Post $Admin.Session @{action='delete';student_id='S20240001';course_id='C0000001'}).Status -eq 403)
    Check 'Expired correction rejected' ((Post $Teacher.Session @{action='correct';csrfToken=$TT;student_id='S20240001';course_id='C0000001';score='95';reason='Expired fixture'}).Status -eq 409)
    Check 'Student cross-account review denied' ((Post $Student.Session @{action='review';csrfToken=$ST;student_id='S20240002';course_id='C0000001';reason='Unauthorized fixture'}).Status -eq 404)
    Sql "INSERT INTO course_info(course_id,course_name,period,credit) VALUES('$FixtureCourse','Temporary Grade Course',32,2),('$SecondCourse','Temporary Grade Course Two',32,2); INSERT INTO lesson_info(teacher_id,course_id,class_time,class_id,student_count) VALUES('T20240001','$FixtureCourse','2024-09-02 08:00:00','CL0001',2),('T20240001','$SecondCourse','2024-09-02 08:00:00','CL0001',2);" | Out-Null
    $Body=@{action='create';csrfToken=$TT;student_id='S20240001';course_id=$FixtureCourse;score='81.50';remark='Temporary test'}
    $Bad=$Body.Clone();$Bad.score='101';Check 'Score range rejected' ((Post $Teacher.Session $Bad).Status -eq 400)
    $Bad=$Body.Clone();$Bad.student_id='S20240003';Check 'Teacher cross-class entry denied' ((Post $Teacher.Session $Bad).Status -eq 404)
    Check 'Teacher grade creation' ((Post $Teacher.Session $Body).Status -eq 200 -and (CurrentScore 'S20240001' $FixtureCourse) -eq '81.50')
    Check 'Duplicate grade rejected' ((Post $Teacher.Session $Body).Status -eq 409)
    Check 'Invalid Excel score rejected' ((Import-Workbook $Teacher.Session $TT $SecondCourse '101') -eq 400 -and (Sql "SELECT COUNT(*) FROM grade_info WHERE course_id='$SecondCourse';") -eq '0')
    Check 'Excel batch rollback on duplicate' ((Import-Workbook $Teacher.Session $TT $SecondCourse '89.25' $SecondCourse) -eq 409 -and (Sql "SELECT COUNT(*) FROM grade_info WHERE course_id='$SecondCourse';") -eq '0')
    Check 'Excel two-row import' ((Import-Workbook $Teacher.Session $TT $FixtureCourse '89.25' $SecondCourse) -eq 200 -and (CurrentScore 'S20240002' $FixtureCourse) -eq '89.25' -and (CurrentScore 'S20240002' $SecondCourse) -eq '91.00')
    Check 'Duplicate Excel grade rejected' ((Import-Workbook $Teacher.Session $TT $FixtureCourse) -eq 409)
    $Body.course_id=$SecondCourse;Check 'Second course grade creation' ((Post $Teacher.Session $Body).Status -eq 200)
    Check 'Six-row pagination' (([regex]::Matches((Grade $Admin.Session).Content,'data-student-id=')).Count -eq 6 -and ([regex]::Matches((Grade $Admin.Session '/grades?page=2').Content,'data-student-id=')).Count -eq 2)
    $Change=@{action='correct';csrfToken=$TT;student_id='S20240001';course_id=$FixtureCourse;score='84.75';reason='Temporary correction'}
    Check 'Correction request submitted' ((Post $Teacher.Session $Change).Status -eq 200 -and (CurrentScore 'S20240001' $FixtureCourse) -eq '81.50')
    $Id=Sql "SELECT request_id FROM grade_request WHERE course_id='$FixtureCourse' AND request_type='CORRECTION';"
    Check 'Pending correction duplicate rejected' ((Post $Teacher.Session $Change).Status -eq 409)
    Check 'Teacher approval denied' ((Post $Teacher.Session @{action='approve';csrfToken=$TT;request_id=$Id;decision='Not authorized'}).Status -eq 403)
    Check 'Administrator correction approval' ((Post $Admin.Session @{action='approve';csrfToken=$AT;request_id=$Id;decision='Approved fixture'}).Status -eq 200 -and (CurrentScore 'S20240001' $FixtureCourse) -eq '84.75')
    Check 'Repeated approval rejected' ((Post $Admin.Session @{action='approve';csrfToken=$AT;request_id=$Id;decision='Repeat'}).Status -eq 409)
    Check 'Student review request' ((Post $Student.Session @{action='review';csrfToken=$ST;student_id='S20240001';course_id=$FixtureCourse;reason='Temporary review'}).Status -eq 200)
    $ReviewId=Sql "SELECT request_id FROM grade_request WHERE course_id='$FixtureCourse' AND request_type='REVIEW';"
    Check 'Active request prevents grade deletion' ((Post $Admin.Session @{action='delete';csrfToken=$AT;student_id='S20240001';course_id=$FixtureCourse}).Status -eq 409)
    Check 'Administrator assigns reviewer' ((Post $Admin.Session @{action='assign';csrfToken=$AT;request_id=$ReviewId;reviewer_id='T20240002';decision='Assigned fixture'}).Status -eq 200)
    Check 'Unassigned reviewer denied' ((Post $Teacher.Session @{action='report';csrfToken=$TT;request_id=$ReviewId;decision='Unauthorized report';score='86'}).Status -eq 403)
    Check 'Assigned reviewer submits result' ((Post $OtherTeacher.Session @{action='report';csrfToken=$OT;request_id=$ReviewId;decision='Verified error';score='86'}).Status -eq 200 -and (CurrentScore 'S20240001' $FixtureCourse) -eq '84.75')
    Check 'Administrator resolves review' ((Post $Admin.Session @{action='resolve';csrfToken=$AT;request_id=$ReviewId;decision='Review complete'}).Status -eq 200 -and (CurrentScore 'S20240001' $FixtureCourse) -eq '86.00')
    Check 'Student sees resolved result' ((Grade $Student.Session).Content -match 'RESOLVED' -and (Grade $Student.Session).Content -match 'Review complete')
    Check 'Second correction submitted' ((Post $Teacher.Session @{action='correct';csrfToken=$TT;student_id='S20240001';course_id=$SecondCourse;score='99';reason='Rejection fixture'}).Status -eq 200)
    $RejectId=Sql "SELECT request_id FROM grade_request WHERE course_id='$SecondCourse' AND request_type='CORRECTION';"
    Check 'Rejected correction preserves grade' ((Post $Admin.Session @{action='reject';csrfToken=$AT;request_id=$RejectId;decision='Rejected fixture'}).Status -eq 200 -and (CurrentScore 'S20240001' $SecondCourse) -eq '81.50')
    Check 'Administrator single grade deletion' ((Post $Admin.Session @{action='delete';csrfToken=$AT;student_id='S20240001';course_id=$FixtureCourse}).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM grade_info WHERE student_id='S20240001' AND course_id='$FixtureCourse';") -eq '0')
    Check 'Administrator batch grade deletion' ((Post $Admin.Session ("action=deleteBatch&csrfToken=$AT&keys=S20240002%3A$FixtureCourse&keys=S20240001%3A$SecondCourse&keys=S20240002%3A$SecondCourse")).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM grade_info WHERE course_id IN ($Ids);") -eq '0')
    $RunOK=$true
} catch {
    Write-Host "[ERROR] Grade tests stopped at line $($_.InvocationInfo.ScriptLineNumber). Error type: $($_.Exception.GetType().FullName)"
} finally {
    if($FixtureReady){try {Sql "DELETE FROM grade_request WHERE course_id IN ($Ids); DELETE FROM grade_info WHERE course_id IN ($Ids); DELETE FROM lesson_info WHERE course_id IN ($Ids); DELETE FROM course_info WHERE course_id IN ($Ids);" | Out-Null
        if((Snapshot) -cne $Before){throw 'Baseline mismatch.'};if($RunOK){Check 'Original data preserved' $true}
    }catch{$CleanupOK=$false;Write-Host '[ERROR] Fixture cleanup or baseline comparison failed.'}}
    foreach($Image in $script:ImageFiles){Remove-Item -LiteralPath $Image -Force -ErrorAction SilentlyContinue}
}
Write-Host "Total Tests: $script:Total";Write-Host "Passed: $script:Passed";Write-Host "Failed: $($script:Total-$script:Passed)"
if($RunOK -and $CleanupOK -and $script:Passed -eq $script:Total){Write-Host 'OVERALL RESULT: PASS';exit 0}
Write-Host 'OVERALL RESULT: FAIL';exit 1

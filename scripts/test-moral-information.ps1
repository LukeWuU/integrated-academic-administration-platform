$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object 'System.Collections.Generic.List[string]'
$Marker = 'MoralTest-' + [guid]::NewGuid().ToString('N')
$Category = 'Q' + [guid]::NewGuid().ToString('N').Substring(0,10).ToUpperInvariant()
$I1 = $Category + 'A'
$I2 = $Category + 'B'
$I3 = $Category + 'C'
$Before = $null
$FixtureReady = $false
$RunOK = $false
$CleanupOK = $false
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'A moral assessment test failed.' }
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
        Write-Host "Moral assessment page marker: $($Page.Content -match 'id="moral-panel"')"
        Write-Host "Login page marker: $($Page.Content -match 'id="login-panel"')"
        throw 'Form security token was not found.'
    }
    return $Match.Groups[1].Value
}
function Read-Captcha($Session) {
    $ImageFile = Join-Path ([IO.Path]::GetTempPath()) ('sims-moral-captcha-'+[guid]::NewGuid().ToString('N')+'.png')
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
    Sql 'SELECT * FROM moral_info ORDER BY moral_id; SELECT * FROM moral_indicator_info ORDER BY moral_indicator_id; SELECT * FROM student_moral_record ORDER BY student_id,moral_indicator_id,teacher_id,study_year,semester;'
}
function Page($Session,[string]$Path='/moral') { Request $Session $Path }
function Has-Student($Result,[string]$Id) { $Result.Content.Contains(('data-student-id="'+$Id+'"')) }
function Post($Session,$Token,[hashtable]$Body) { $Body['csrfToken']=$Token; Request $Session '/moral' 'Post' $Body }
function Score([string]$Student,[string]$Indicator,[string]$Value,[string]$Cat=$Category,[string]$Year='1',[string]$Semester='1') {
    return @{action='score';category=$Cat;student_id=$Student;indicator=$Indicator;score=$Value;year=$Year;semester=$Semester;remark=$Marker}
}
function Indicator([string]$Id,[string]$Maximum,[string]$Action='createIndicator') {
    return @{action=$Action;category=$Category;indicator=$Id;name='Temporary Indicator';type='Test';maximum=$Maximum;remark=$Marker}
}
function RowCount { Sql "SELECT COUNT(*) FROM student_moral_record r JOIN moral_indicator_info i ON i.moral_indicator_id=r.moral_indicator_id WHERE i.moral_id='$Category';" }
try {
    if ($BaseUrl -notmatch '^http://127\.0\.0\.1:18080/') { throw 'Use the isolated local test runner only.' }
    # Require the synthetic baseline before creating any temporary scoring data.
    $Counts=Sql "SELECT (SELECT COUNT(*) FROM student_info),(SELECT COUNT(*) FROM student_info WHERE student_name LIKE 'Demo Student %'),(SELECT COUNT(*) FROM moral_info),(SELECT COUNT(*) FROM moral_indicator_info),(SELECT COUNT(*) FROM student_moral_record),(SELECT COUNT(*) FROM student_moral_record r JOIN moral_indicator_info i ON i.moral_indicator_id=r.moral_indicator_id WHERE i.moral_id='M0002');"
    if ($Counts -ne "4`t4`t2`t12`t8`t0" -or (Sql "SELECT COUNT(*) FROM moral_info WHERE moral_id='$Category';") -ne '0' -or (Sql "SELECT COUNT(*) FROM moral_indicator_info WHERE moral_indicator_id IN ('$I1','$I2','$I3');") -ne '0') { throw 'Expected an untouched demonstration database. No test changes were made.' }
    if ((Sql "SELECT COUNT(*) FROM student_info WHERE (student_id IN ('S20240001','S20240002') AND class_id='CL0001' AND college_id='CO001') OR (student_id IN ('S20240003','S20240004') AND class_id='CL0002' AND college_id='CO002');") -ne '4') { throw 'Unexpected demonstration class membership.' }
    $Before=Snapshot
    $FixtureReady=$true
    Check 'Comprehensive catalog installed' ((Sql "SELECT COUNT(*) FROM moral_indicator_info WHERE moral_id='M0002' AND max_score=10;") -eq '10')
    Check 'Legacy catalog preserved' ((Sql "SELECT COUNT(*) FROM moral_indicator_info WHERE moral_id='M0001' AND max_score=10;") -eq '2')
    Check 'No original score exceeds maximum' ((Sql 'SELECT COUNT(*) FROM student_moral_record r JOIN moral_indicator_info i ON i.moral_indicator_id=r.moral_indicator_id WHERE r.score>i.max_score;') -eq '0')
    $Anon=New-Object Microsoft.PowerShell.Commands.WebRequestSession
    Check 'Anonymous access denied' ((Page $Anon).Content -match 'id="login-panel"')
    $A=Login 'admin'; $T=Login 'T20240001'; $S=Login 'S20240001'
    Check 'Menu available for authorized roles' ($A.Page.Content -match 'id="moral-information-link"' -and $T.Page.Content -match 'id="moral-information-link"' -and $S.Page.Content -match 'id="moral-information-link"')
    $AP=Page $A.Session; $TP=Page $T.Session; $SP=Page $S.Session
    $AT=Get-Token $AP; $TT=Get-Token $TP; $ST=Get-Token $SP
    Check 'Administrator sees all students' ($AP.Status -eq 200 -and (Has-Student $AP 'S20240001') -and (Has-Student $AP 'S20240004'))
    Check 'Teacher sees own college' ($TP.Status -eq 200 -and (Has-Student $TP 'S20240002') -and -not (Has-Student $TP 'S20240003'))
    Check 'Student sees own record only' ($SP.Status -eq 200 -and (Has-Student $SP 'S20240001') -and -not (Has-Student $SP 'S20240002'))
    Check 'Administrator can manage but cannot score' ($AP.Content -match 'value="createCategory"' -and $AP.Content -notmatch 'value="batchScore"')
    Check 'Teacher can score but cannot manage' ($TP.Content -match 'value="batchScore"' -and $TP.Content -notmatch 'value="createCategory"')
    Check 'Student cannot manage or score' ($SP.Content -notmatch 'value="createCategory"|value="batchScore"|value="score"')
    Check 'Teacher cross-college detail denied' ((Page $T.Session '/moral?id=S20240003').Status -eq 404)
    Check 'Student cross-record detail denied' ((Page $S.Session '/moral?id=S20240002').Status -eq 404)
    Check 'Student cross-record search empty' ((Page $S.Session '/moral?q=S20240002').Content -match 'No matching student records')
    Check 'Student name search' ((Has-Student (Page $A.Session '/moral?q=Demo%20Student%20Two') 'S20240002') -and -not (Has-Student (Page $A.Session '/moral?q=Demo%20Student%20Two') 'S20240001'))
    Check 'Class filter' ((Has-Student (Page $A.Session '/moral?class_id=CL0002') 'S20240003') -and -not (Has-Student (Page $A.Session '/moral?class_id=CL0002') 'S20240001'))
    Check 'Invalid study year rejected' ((Page $A.Session '/moral?year=5').Status -eq 400)
    Check 'Invalid semester rejected' ((Page $A.Session '/moral?semester=3').Status -eq 400)
    Check 'Page bounds clamped' ((Page $A.Session '/moral?page=100000').Content -match 'Page 1 of 1')
    Check 'Unknown category rejected' ((Page $A.Session "/moral?category=$Category").Status -eq 404)
    $Legacy=Page $S.Session '/moral?category=M0001&id=S20240001'
    Check 'Historical score is normalized' ($Legacy.Status -eq 200 -and $Legacy.Content -match '92\.50' -and $Legacy.Content -match 'Academic Integrity')
    Check 'Historical category protected' ($Legacy.Content -match 'id="catalog-locked"')
    Check 'Comprehensive category does not mix historical grades' ($SP.Content -notmatch '92\.50|Academic Integrity' -and $SP.Content -match 'Incomplete')
    Check 'Historical final result incomplete' ($Legacy.Content -match 'Four-year result:\s*Incomplete')
    $Create=@{action='createCategory';category=$Category;name='Temporary Assessment';maximum='20';remark=$Marker}
    Check 'CSRF required' ((Request $A.Session '/moral' 'Post' $Create).Status -eq 403)
    Check 'Teacher catalog creation denied' ((Post $T.Session $TT $Create).Status -eq 403)
    Check 'Student catalog creation denied' ((Post $S.Session $ST $Create).Status -eq 403)
    Check 'Administrator creates category' ((Post $A.Session $AT $Create).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM moral_info WHERE moral_id='$Category';") -eq '1')
    Check 'Duplicate category rejected' ((Post $A.Session $AT $Create).Status -eq 409)
    Check 'Category update' ((Post $A.Session $AT @{action='updateCategory';category=$Category;name='Updated Assessment';maximum='25';remark=$Marker}).Status -eq 200 -and (Sql "SELECT moral_sum FROM moral_info WHERE moral_id='$Category';") -eq '25.00')
    Check 'Add first indicator' ((Post $A.Session $AT (Indicator $I1 '10')).Status -eq 200)
    Check 'Unallocated catalog cannot be scored' ((Post $T.Session $TT (Score 'S20240001' $I1 '8')).Status -eq 409)
    Check 'Indicator maximum validation' ((Post $A.Session $AT (Indicator $I2 '101')).Status -eq 400)
    Check 'Indicator total validation' ((Post $A.Session $AT (Indicator $I2 '16')).Status -eq 400)
    Check 'Add second indicator' ((Post $A.Session $AT (Indicator $I2 '10')).Status -eq 200)
    Check 'Add unused indicator' ((Post $A.Session $AT (Indicator $I3 '5')).Status -eq 200)
    Check 'Delete unused indicator' ((Post $A.Session $AT @{action='deleteIndicator';category=$Category;indicator=$I3}).Status -eq 200)
    Check 'Set indicator weight' ((Post $A.Session $AT (Indicator $I2 '15' 'updateIndicator')).Status -eq 200 -and (Sql "SELECT max_score FROM moral_indicator_info WHERE moral_indicator_id='$I2';") -eq '15.00')
    Check 'Reject lowering category maximum below allocated total' ((Post $A.Session $AT @{action='updateCategory';category=$Category;name='Updated Assessment';maximum='20';remark=$Marker}).Status -eq 400)
    Check 'Nonempty category deletion rejected' ((Post $A.Session $AT @{action='deleteCategory';category=$Category}).Status -eq 409)
    Check 'Administrator scoring denied' ((Post $A.Session $AT (Score 'S20240001' $I1 '8')).Status -eq 403)
    Check 'Student scoring denied' ((Post $S.Session $ST (Score 'S20240001' $I1 '8')).Status -eq 403)
    Check 'Teacher cross-college scoring denied' ((Post $T.Session $TT (Score 'S20240003' $I1 '8')).Status -eq 404)
    Check 'Teacher unassigned semester scoring denied' ((Post $T.Session $TT (Score 'S20240001' $I1 '8' $Category '1' '2')).Status -eq 404)
    Check 'Above-indicator score denied' ((Post $T.Session $TT (Score 'S20240001' $I1 '10.01')).Status -eq 400)
    Check 'Negative score denied' ((Post $T.Session $TT (Score 'S20240001' $I1 '-1')).Status -eq 400)
    Check 'Score cannot reference another category' ((Post $T.Session $TT (Score 'S20240001' 'MI0001' '8')).Status -eq 404)
    Check 'Teacher records own score' ((Post $T.Session $TT (Score 'S20240001' $I1 '8')).Status -eq 200 -and (RowCount) -eq '1')
    $Detail="/moral?category=$Category&id=S20240001"
    Check 'Partial assessment remains incomplete' ((Page $S.Session $Detail).Content -match 'Incomplete' -and (Page $S.Session $Detail).Content -notmatch '80\.00')
    Check 'Teacher updates own score' ((Post $T.Session $TT (Score 'S20240001' $I1 '9')).Status -eq 200 -and (Sql "SELECT score FROM student_moral_record WHERE student_id='S20240001' AND moral_indicator_id='$I1' AND teacher_id='T20240001';") -eq '9.00' -and (RowCount) -eq '1')
    Check 'Teacher completes assessment' ((Post $T.Session $TT (Score 'S20240001' $I2 '12')).Status -eq 200 -and (RowCount) -eq '2')
    Check 'Weighted semester result is correct' ((Page $S.Session $Detail).Content -match '84\.00')
    Check 'Missing second semester keeps annual result incomplete' ((Page $S.Session $Detail).Content -match 'Four-year result:\s*Incomplete')
    Check 'Scored indicator deletion rejected' ((Post $A.Session $AT @{action='deleteIndicator';category=$Category;indicator=$I1}).Status -eq 409)
    Check 'Scored indicator weight change rejected' ((Post $A.Session $AT (Indicator $I1 '8' 'updateIndicator')).Status -eq 409)
    Check 'Scored category change rejected' ((Post $A.Session $AT @{action='updateCategory';category=$Category;name='Changed';maximum='25';remark=$Marker}).Status -eq 409)
    Check 'Scored catalog cannot add indicators' ((Post $A.Session $AT (Indicator $I3 '1')).Status -eq 409)
    $Batch=@{action='batchScore';category=$Category;student_ids='S20240002,S20240003';indicator=$I1;score='7';year='1';semester='1';remark=$Marker}
    Check 'Invalid batch rolled back' ((Post $T.Session $TT $Batch).Status -eq 404 -and (RowCount) -eq '2')
    $Batch.student_ids='S20240001,S20240001'
    Check 'Duplicate batch rejected' ((Post $T.Session $TT $Batch).Status -eq 400)
    $Batch.student_ids=(1..51 | ForEach-Object { 'S'+$_ }) -join ','
    Check 'Oversized batch rejected' ((Post $T.Session $TT $Batch).Status -eq 400)
    $Batch.student_ids='S20240001,S20240002'
    Check 'Valid batch saves two assigned scores' ((Post $T.Session $TT $Batch).Status -eq 200 -and (RowCount) -eq '3' -and (Sql "SELECT COUNT(*) FROM student_moral_record WHERE moral_indicator_id='$I1' AND score=7;") -eq '2')
    Check 'Batch update reflected in semester result' ((Page $S.Session $Detail).Content -match '76\.00')
    Check 'Authorized scholarship reference initially incomplete' ((Page $A.Session '/status?id=S20240001').Content -match 'No completed comprehensive assessment')
    # Complete a temporary comprehensive assessment; the original two-indicator records remain untouched.
    $Complete=$true
    foreach ($N in 3..12) { $IndicatorId='MI{0:0000}' -f $N; if ((Post $T.Session $TT (Score 'S20240001' $IndicatorId '8' 'M0002')).Status -ne 200) {$Complete=$false;break} }
    Check 'Comprehensive assessment completion' ($Complete -and (Sql "SELECT COUNT(*) FROM student_moral_record WHERE student_id='S20240001' AND remark='$Marker' AND moral_indicator_id IN ('MI0003','MI0004','MI0005','MI0006','MI0007','MI0008','MI0009','MI0010','MI0011','MI0012');") -eq '10')
    Check 'Comprehensive score is eighty' ((Page $S.Session '/moral?category=M0002&id=S20240001').Content -match '80\.00')
    $RefA=Page $A.Session '/status?id=S20240001'; $RefS=Page $S.Session '/status?id=S20240001'; $RefT=Page $T.Session '/status?id=S20240001'
    Check 'Scholarship reviewer sees completed moral reference' ($RefA.Content -match '(?s)id="scholarship-moral-reference".*?80\.00.*?</table>')
    Check 'Student sees own scholarship moral reference' ($RefS.Content -match '(?s)id="scholarship-moral-reference".*?80\.00.*?</table>')
    Check 'Teacher cannot see scholarship reference' ($RefT.Status -eq 200 -and $RefT.Content -notmatch 'id="scholarship-moral-reference"')
    Check 'Legacy records unchanged during scoring' ((Page $S.Session '/moral?category=M0001&id=S20240001').Content -match '92\.50')
    $RunOK=$true
} catch {
    Write-Host "[ERROR] Moral suite stopped at line $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)"
} finally {
    try {
        if ($FixtureReady) {
            # Delete only records owned by this test, never the historical catalog.
            $null=Sql "START TRANSACTION; DELETE r FROM student_moral_record r JOIN moral_indicator_info i ON i.moral_indicator_id=r.moral_indicator_id WHERE i.moral_id='$Category' OR (i.moral_id='M0002' AND r.student_id='S20240001' AND r.teacher_id='T20240001' AND r.study_year=1 AND r.semester=1 AND r.remark='$Marker'); DELETE FROM moral_indicator_info WHERE moral_id='$Category'; DELETE FROM moral_info WHERE moral_id='$Category'; COMMIT;"
            Check 'Temporary assessment data removed' ((Sql "SELECT COUNT(*) FROM moral_info WHERE moral_id='$Category';") -eq '0' -and (Sql "SELECT COUNT(*) FROM student_moral_record WHERE remark='$Marker';") -eq '0')
            Check 'Original moral data preserved' ((Snapshot) -ceq $Before)
        }
        $CleanupOK=$true
    } catch { Write-Host '[ERROR] Moral test cleanup or original-data comparison failed.' }
    foreach ($File in $script:ImageFiles) { Remove-Item -LiteralPath $File -Force -ErrorAction SilentlyContinue }
}
Write-Host "Total Tests: $script:Total"
Write-Host "Passed: $script:Passed"
Write-Host "Failed: $($script:Total-$script:Passed)"
if ($RunOK -and $CleanupOK -and $script:Total -eq $script:Passed) { Write-Host 'OVERALL RESULT: PASS'; exit 0 }
Write-Host 'OVERALL RESULT: FAIL'; exit 1

$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object 'System.Collections.Generic.List[string]'
$FixtureRooms = @(1..5 | ForEach-Object { 'Z' + [guid]::NewGuid().ToString('N').Substring(0,4).ToUpperInvariant() })
$RoomOne = $FixtureRooms[0]
$RoomTwo = $FixtureRooms[1]
$Ids = ($FixtureRooms | ForEach-Object { "'$_'" }) -join ','
$FixtureStudent = 'QD' + [guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant()
$Marker = 'DormTest-' + [guid]::NewGuid().ToString('N')
$FixtureReady = $false
$RunOK = $false
$CleanupOK = $false
$Before = $null
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'A dormitory information test failed.' }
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
        Write-Host "Dormitory page marker: $($Page.Content -match 'id="dormitory-panel"')"
        Write-Host "Login page marker: $($Page.Content -match 'id="login-panel"')"
        throw 'Form security token was not found.'
    }
    return $Match.Groups[1].Value
}
function Read-Captcha($Session) {
    $ImageFile = Join-Path ([IO.Path]::GetTempPath()) ('sims-dormitory-captcha-'+[guid]::NewGuid().ToString('N')+'.png')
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
    Sql 'SELECT * FROM college_info ORDER BY college_id; SELECT * FROM major_info ORDER BY major_id; SELECT * FROM class_info ORDER BY class_id; SELECT * FROM student_info ORDER BY student_id; SELECT * FROM teacher_info ORDER BY teacher_id; SELECT * FROM lesson_info ORDER BY teacher_id,course_id,class_time,class_id; SELECT * FROM dormitory_info ORDER BY dormitory_id; SELECT * FROM grade_info ORDER BY student_id,course_id; SELECT * FROM course_selection ORDER BY student_id,course_id; SELECT * FROM grade_request ORDER BY request_id; SELECT account_id,username,role_id,enabled,SHA2(password_hash,256) FROM user_account ORDER BY account_id; SELECT * FROM dormitory_rating ORDER BY dormitory_id,rating_month; SELECT * FROM dormitory_request ORDER BY request_id;'
}
function Count-Mismatches {
    Sql 'SELECT (SELECT COUNT(*) FROM college_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id) OR teacher_count<>(SELECT COUNT(*) FROM teacher_info t WHERE t.college_id=c.college_id))+(SELECT COUNT(*) FROM major_info m WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id))+(SELECT COUNT(*) FROM class_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id))+(SELECT COUNT(*) FROM lesson_info l WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id))+(SELECT COUNT(*) FROM dormitory_info d WHERE resident_count<>(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id));'
}
function Dorm-Page($Session,[string]$Path='/dormitories') { Request $Session $Path }
function Has-Room($Page,[string]$Id) { return $Page.Content.Contains(('data-dormitory-id="'+$Id+'"')) }
function Has-Member($Page,[string]$Id) { return $Page.Content.Contains(('data-member-id="'+$Id+'"')) }
function Has-Request($Page,[string]$Id) { return $Page.Content.Contains(('data-request-id="'+$Id+'"')) }
function Post-Dorm($Session,$Token,[hashtable]$Body) { $Body['csrfToken']=$Token; Request $Session '/dormitories' 'Post' $Body }
function Room-Body([string]$Action,[string]$Id,[string]$Building,[string]$Room,[string]$Area='24.50') { return @{action=$Action;dormitory_id=$Id;building_number=$Building;room_number=$Room;dormitory_area=$Area;dormitory_address='Temporary residence';remark=$Marker} }
function Assign-Body([string]$Student,[string]$Room) { return @{action='assign';student_id=$Student;dormitory_id=$Room} }
function Request-State([string]$Id) { Sql "SELECT request_state FROM dormitory_request WHERE request_id=$Id;" }
function Latest-Request([string]$Type,[string]$Student) { $Id=Sql "SELECT MAX(request_id) FROM dormitory_request WHERE request_type='$Type' AND student_id='$Student' AND reason='$Marker';"; if($Id -notmatch '^[1-9][0-9]*$'){throw 'Temporary request was not found.'};return $Id }
try {
    # This suite uses only the known synthetic accounts and requires an untouched local baseline.
    if ($BaseUrl -notmatch '^http://127\.0\.0\.1:18080/') { throw 'Run this suite only through the isolated local test runner.' }
    if ((Sql "SELECT COUNT(*) FROM student_info WHERE student_name LIKE 'Demo Student %';") -ne '4' -or (Sql 'SELECT COUNT(*) FROM student_info;') -ne '4' -or (Sql 'SELECT COUNT(*) FROM dormitory_info;') -ne '2' -or (Sql "SELECT COUNT(*) FROM student_info WHERE (student_id IN ('S20240001','S20240002') AND dormitory_id='D0001') OR (student_id IN ('S20240003','S20240004') AND dormitory_id='D0002');") -ne '4' -or (Sql 'SELECT COUNT(*) FROM dormitory_request; SELECT COUNT(*) FROM dormitory_rating;') -ne "0`n0") { throw 'Expected a clean demonstration database. No test changes were made.' }
    if (@($FixtureRooms | Select-Object -Unique).Count -ne 5 -or (Sql "SELECT COUNT(*) FROM dormitory_info WHERE dormitory_id IN ($Ids);") -ne '0' -or (Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$FixtureStudent';") -ne '0') { throw 'Fixture identifier collision.' }
    $Before=Snapshot
    $FixtureReady=$true
    Check 'Initial occupancy consistent' ((Count-Mismatches) -eq '0')
    $Anon=New-Object Microsoft.PowerShell.Commands.WebRequestSession
    Check 'Anonymous dormitory access redirected' ((Dorm-Page $Anon).Content -match 'id="login-panel"')
    $A=Login 'admin';$T=Login 'T20240001';$S=Login 'S20240001';$Peer=Login 'S20240003';$Roommate=Login 'S20240002'
    Check 'Dormitory menu visible to authorized roles' ($A.Page.Content -match 'id="dormitory-information-link"' -and $T.Page.Content -match 'id="dormitory-information-link"' -and $S.Page.Content -match 'id="dormitory-information-link"')
    $AP=Dorm-Page $A.Session;$TP=Dorm-Page $T.Session;$SP=Dorm-Page $S.Session;$PP=Dorm-Page $Peer.Session;$RP=Dorm-Page $Roommate.Session
    $AT=Get-Token $AP;$TT=Get-Token $TP;$ST=Get-Token $SP;$PT=Get-Token $PP;$RT=Get-Token $RP
    Check 'Administrator dormitory list' ($AP.Status -eq 200 -and (Has-Room $AP 'D0001') -and (Has-Room $AP 'D0002') -and $AP.Content -match 'id="dormitory-editor"')
    Check 'Teacher assigned dormitory list' ($TP.Status -eq 200 -and (Has-Room $TP 'D0001') -and -not (Has-Room $TP 'D0002') -and $TP.Content -notmatch 'id="dormitory-editor"')
    Check 'Student own dormitory list' ($SP.Status -eq 200 -and (Has-Room $SP 'D0001') -and -not (Has-Room $SP 'D0002') -and $SP.Content -notmatch 'id="assignment-editor"')
    Check 'Protected page cache control' ($AP.Headers['Cache-Control'] -match 'no-store')
    Check 'Teacher other-room detail denied' ((Dorm-Page $T.Session '/dormitories?id=D0002').Status -eq 404)
    Check 'Student other-room detail denied' ((Dorm-Page $S.Session '/dormitories?id=D0002').Status -eq 404)
    $TD=Dorm-Page $T.Session '/dormitories?id=D0001';$SD=Dorm-Page $S.Session '/dormitories?id=D0001'
    Check 'Teacher assigned residents visible' ((Has-Member $TD 'S20240001') -and (Has-Member $TD 'S20240002'))
    Check 'Student roster exposes own record only' ((Has-Member $SD 'S20240001') -and -not (Has-Member $SD 'S20240002'))
    Check 'Building filter' ((Has-Room (Dorm-Page $A.Session '/dormitories?building=B') 'D0002') -and -not (Has-Room (Dorm-Page $A.Session '/dormitories?building=B') 'D0001'))
    Check 'Room number filter' (Has-Room (Dorm-Page $A.Session '/dormitories?room=101') 'D0001')
    Check 'Student identifier filter' ((Has-Room (Dorm-Page $A.Session '/dormitories?member=S20240003') 'D0002') -and -not (Has-Room (Dorm-Page $A.Session '/dormitories?member=S20240003') 'D0001'))
    Check 'Student name filter' (Has-Room (Dorm-Page $A.Session '/dormitories?member=Demo%20Student%20Two') 'D0001')
    Check 'Literal wildcard search' (-not (Has-Room (Dorm-Page $A.Session '/dormitories?q=%25') 'D0001'))
    Check 'Student cannot probe roommate' (-not (Has-Room (Dorm-Page $S.Session '/dormitories?member=S20240002') 'D0001'))
    Check 'Teacher mutation denied' ((Post-Dorm $T.Session $TT @{action='delete';dormitory_id='D0001'}).Status -eq 403)
    Check 'Student assignment denied' ((Post-Dorm $S.Session $ST (Assign-Body 'S20240001' 'D0002')).Status -eq 403)
    Check 'Missing CSRF rejected' ((Request $A.Session '/dormitories' 'Post' @{action='delete';dormitory_id='D0001'}).Status -eq 403)
    Check 'Occupied room protected' ((Post-Dorm $A.Session $AT @{action='delete';dormitory_id='D0001'}).Status -eq 409)
    Check 'Zero area rejected' ((Post-Dorm $A.Session $AT (Room-Body 'create' $RoomOne ($Marker.Substring(0,20)) '1' '0')).Status -eq 400)
    Check 'Duplicate building and room rejected' ((Post-Dorm $A.Session $AT (Room-Body 'create' $RoomOne 'A' '101')).Status -eq 409)
    $Build=$Marker.Substring(0,20);$CreateOK=$true;$N=0
    foreach($Id in $FixtureRooms){$N++;if((Post-Dorm $A.Session $AT (Room-Body 'create' $Id $Build "$N")).Status -ne 200){$CreateOK=$false;break}}
    Check 'Dormitory creation and zero occupancy' ($CreateOK -and (Sql "SELECT COUNT(*) FROM dormitory_info WHERE dormitory_id IN ($Ids) AND resident_count=0;") -eq '5')
    Check 'Duplicate dormitory identifier rejected' ((Post-Dorm $A.Session $AT (Room-Body 'create' $RoomOne $Build '99')).Status -eq 409)
    $P1=Dorm-Page $A.Session '/dormitories?page=1';$P2=Dorm-Page $A.Session '/dormitories?page=2'
    Check 'Six-row pagination' ([regex]::Matches($P1.Content,'data-dormitory-id="').Count -eq 6 -and [regex]::Matches($P2.Content,'data-dormitory-id="').Count -eq 1)
    Check 'Dormitory modification' ((Post-Dorm $A.Session $AT (Room-Body 'update' $RoomOne $Build '91' '25.00')).Status -eq 200 -and (Sql "SELECT CONCAT(room_number,':',dormitory_area) FROM dormitory_info WHERE dormitory_id='$RoomOne';") -eq '91:25.00')
    $NewStudent=@{action='create';student_id=$FixtureStudent;student_name='Temporary Dormitory Member';class_id='CL0001';dormitory_id='';csrfToken=$AT;remark=$Marker;enrollment_date='2024-09-01'}
    Check 'Temporary unassigned student created' ((Request $A.Session '/students' 'Post' $NewStudent).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$FixtureStudent' AND dormitory_id IS NULL;") -eq '1')
    Check 'Unknown room assignment rejected' ((Post-Dorm $A.Session $AT (Assign-Body $FixtureStudent 'ZZZZZ')).Status -eq 400)
    Check 'Student check-in and count' ((Post-Dorm $A.Session $AT (Assign-Body $FixtureStudent $RoomOne)).Status -eq 200 -and (Sql "SELECT resident_count FROM dormitory_info WHERE dormitory_id='$RoomOne';") -eq '1' -and (Count-Mismatches) -eq '0')
    Check 'Room member displayed' (Has-Member (Dorm-Page $A.Session "/dormitories?id=$RoomOne") $FixtureStudent)
    Check 'Teacher sees assigned student room' (Has-Room (Dorm-Page $T.Session "/dormitories?q=$RoomOne") $RoomOne)
    Check 'Occupied temporary room protected' ((Post-Dorm $A.Session $AT @{action='delete';dormitory_id=$RoomOne}).Status -eq 409)
    Check 'Student room reassignment and counts' ((Post-Dorm $A.Session $AT (Assign-Body $FixtureStudent $RoomTwo)).Status -eq 200 -and (Sql "SELECT resident_count FROM dormitory_info WHERE dormitory_id='$RoomOne'; SELECT resident_count FROM dormitory_info WHERE dormitory_id='$RoomTwo';") -eq "0`n1" -and (Count-Mismatches) -eq '0')
    Check 'Teacher loses former room access' ((Dorm-Page $T.Session "/dormitories?id=$RoomOne").Status -eq 404)
    Check 'Student check-out and counts' ((Post-Dorm $A.Session $AT (Assign-Body $FixtureStudent '')).Status -eq 200 -and (Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$FixtureStudent' AND dormitory_id IS NULL;") -eq '1' -and (Count-Mismatches) -eq '0')
    Check 'Missing monthly rating rejected' ((Post-Dorm $S.Session $ST @{action='excellence';reason=$Marker}).Status -eq 409)
    Check 'Rating outside range rejected' ((Post-Dorm $A.Session $AT @{action='rate';dormitory_id='D0001';score='101';remark=$Marker}).Status -eq 400)
    Check 'Low monthly rating saved' ((Post-Dorm $A.Session $AT @{action='rate';dormitory_id='D0001';score='79.99';remark=$Marker}).Status -eq 200)
    Check 'Below-good application rejected' ((Post-Dorm $S.Session $ST @{action='excellence';reason=$Marker}).Status -eq 409)
    Check 'Qualifying monthly rating saved' ((Post-Dorm $A.Session $AT @{action='rate';dormitory_id='D0001';score='80';remark=$Marker}).Status -eq 200)
    Check 'Excellence application submitted' ((Post-Dorm $S.Session $ST @{action='excellence';reason=$Marker}).Status -eq 200)
    $Ex=Latest-Request 'EXCELLENCE' 'S20240001'
    Check 'Duplicate room-month application rejected' ((Post-Dorm $Roommate.Session $RT @{action='excellence';reason=$Marker}).Status -eq 409)
    Check 'Rating locked after application' ((Post-Dorm $A.Session $AT @{action='rate';dormitory_id='D0001';score='90';remark=$Marker}).Status -eq 409)
    Check 'Administrator excellence approval' ((Post-Dorm $A.Session $AT @{action='approve';request_id=$Ex;decision=$Marker}).Status -eq 200 -and (Request-State $Ex) -eq 'APPROVED')
    Check 'Applicant can view excellence result' (Has-Request (Dorm-Page $S.Session) $Ex)
    Check 'Unrelated student cannot view excellence result' (-not (Has-Request (Dorm-Page $Peer.Session) $Ex))
    Check 'Repeat decision rejected' ((Post-Dorm $A.Session $AT @{action='approve';request_id=$Ex;decision=$Marker}).Status -eq 409)
    Check 'Second room monthly rating saved' ((Post-Dorm $A.Session $AT @{action='rate';dormitory_id='D0002';score='85';remark=$Marker}).Status -eq 200)
    Check 'Second room excellence application submitted' ((Post-Dorm $Peer.Session $PT @{action='excellence';reason=$Marker}).Status -eq 200)
    $ExTwo=Latest-Request 'EXCELLENCE' 'S20240003'
    Check 'Administrator excellence rejection' ((Post-Dorm $A.Session $AT @{action='reject';request_id=$ExTwo;decision=$Marker}).Status -eq 200 -and (Request-State $ExTwo) -eq 'REJECTED')
    Check 'Rejected excellence result visible only to applicant' ((Has-Request (Dorm-Page $Peer.Session) $ExTwo) -and -not (Has-Request (Dorm-Page $S.Session) $ExTwo))
    Check 'Same-room exchange rejected' ((Post-Dorm $S.Session $ST @{action='swap';other_student_id='S20240002';reason=$Marker}).Status -eq 409)
    Check 'Exchange request submitted' ((Post-Dorm $S.Session $ST @{action='swap';other_student_id='S20240003';reason=$Marker}).Status -eq 200)
    $Swap=Latest-Request 'SWAP' 'S20240001'
    Check 'Waiting for invited consent' ((Request-State $Swap) -eq 'WAITING_CONSENT' -and (Has-Request (Dorm-Page $Peer.Session) $Swap))
    Check 'Approval before consent rejected' ((Post-Dorm $A.Session $AT @{action='approve';request_id=$Swap;decision=$Marker}).Status -eq 409)
    Check 'Applicant cannot consent for peer' ((Post-Dorm $S.Session $ST @{action='consent';request_id=$Swap}).Status -eq 404)
    Check 'Unrelated student cannot consent' ((Post-Dorm $Roommate.Session $RT @{action='consent';request_id=$Swap}).Status -eq 404)
    Check 'Duplicate active exchange rejected' ((Post-Dorm $S.Session $ST @{action='swap';other_student_id='S20240003';reason=$Marker}).Status -eq 409)
    Check 'Invited student declines exchange' ((Post-Dorm $Peer.Session $PT @{action='decline';request_id=$Swap}).Status -eq 200 -and (Request-State $Swap) -eq 'REJECTED')
    Check 'New exchange can be submitted' ((Post-Dorm $S.Session $ST @{action='swap';other_student_id='S20240003';reason=$Marker}).Status -eq 200)
    $Swap=Latest-Request 'SWAP' 'S20240001'
    Check 'Invited student consents' ((Post-Dorm $Peer.Session $PT @{action='consent';request_id=$Swap}).Status -eq 200 -and (Request-State $Swap) -eq 'PENDING')
    Check 'Administrator can reject consented exchange' ((Post-Dorm $A.Session $AT @{action='reject';request_id=$Swap;decision=$Marker}).Status -eq 200 -and (Request-State $Swap) -eq 'REJECTED')
    Check 'Stale exchange submitted' ((Post-Dorm $S.Session $ST @{action='swap';other_student_id='S20240003';reason=$Marker}).Status -eq 200)
    $Stale=Latest-Request 'SWAP' 'S20240001'
    Check 'Stale exchange consented' ((Post-Dorm $Peer.Session $PT @{action='consent';request_id=$Stale}).Status -eq 200)
    Check 'Intervening room assignment succeeds' ((Post-Dorm $A.Session $AT (Assign-Body 'S20240001' $RoomOne)).Status -eq 200)
    Check 'Approval after assignment change rejected' ((Post-Dorm $A.Session $AT @{action='approve';request_id=$Stale;decision=$Marker}).Status -eq 409 -and (Request-State $Stale) -eq 'PENDING' -and (Sql "SELECT dormitory_id FROM student_info WHERE student_id='S20240001';") -eq $RoomOne)
    Check 'Stale exchange rejected by administrator' ((Post-Dorm $A.Session $AT @{action='reject';request_id=$Stale;decision=$Marker}).Status -eq 200)
    Check 'Assignment restored after stale exchange' ((Post-Dorm $A.Session $AT (Assign-Body 'S20240001' 'D0001')).Status -eq 200 -and (Count-Mismatches) -eq '0')
    Check 'Final exchange submitted' ((Post-Dorm $S.Session $ST @{action='swap';other_student_id='S20240003';reason=$Marker}).Status -eq 200)
    $Swap=Latest-Request 'SWAP' 'S20240001'
    Check 'Final exchange consented' ((Post-Dorm $Peer.Session $PT @{action='consent';request_id=$Swap}).Status -eq 200)
    Check 'Approved exchange updates both assignments atomically' ((Post-Dorm $A.Session $AT @{action='approve';request_id=$Swap;decision=$Marker}).Status -eq 200 -and (Request-State $Swap) -eq 'APPROVED' -and (Sql "SELECT dormitory_id FROM student_info WHERE student_id='S20240001'; SELECT dormitory_id FROM student_info WHERE student_id='S20240003';") -eq "D0002`nD0001" -and (Count-Mismatches) -eq '0')
    Check 'Student access follows new room' ((Dorm-Page $S.Session '/dormitories?id=D0001').Status -eq 404 -and (Dorm-Page $S.Session '/dormitories?id=D0002').Status -eq 200)
    Check 'Student cannot approve own exchange' ((Post-Dorm $S.Session $ST @{action='approve';request_id=$Swap;decision=$Marker}).Status -eq 403)
    Check 'Both original assignments restored' ((Post-Dorm $A.Session $AT (Assign-Body 'S20240001' 'D0001')).Status -eq 200 -and (Post-Dorm $A.Session $AT (Assign-Body 'S20240003' 'D0002')).Status -eq 200 -and (Count-Mismatches) -eq '0')
    Check 'Temporary student deleted' ((Request $A.Session '/students' 'Post' @{action='delete';student_id=$FixtureStudent;csrfToken=$AT}).Status -eq 200 -and (Count-Mismatches) -eq '0')
    $DeleteOK=$true;foreach($Id in $FixtureRooms){if((Post-Dorm $A.Session $AT @{action='delete';dormitory_id=$Id}).Status -ne 200){$DeleteOK=$false;break}}
    Check 'Empty rooms deleted' ($DeleteOK -and (Sql "SELECT COUNT(*) FROM dormitory_info WHERE dormitory_id IN ($Ids);") -eq '0')
    $RunOK=$true
} catch {Write-Host "[ERROR] Dormitory test stopped at line $($_.InvocationInfo.ScriptLineNumber).";Write-Host "Error type: $($_.Exception.GetType().FullName)"}
finally {
    if($FixtureReady){try{
        # Restore only the known demonstration assignments and remove records owned by this run.
        Sql "START TRANSACTION; DELETE FROM dormitory_request WHERE reason='$Marker'; DELETE FROM dormitory_rating WHERE remark='$Marker'; UPDATE student_info SET dormitory_id='D0001' WHERE student_id='S20240001'; UPDATE student_info SET dormitory_id='D0002' WHERE student_id='S20240003'; DELETE FROM student_info WHERE student_id='$FixtureStudent'; UPDATE dormitory_info d SET resident_count=(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id); UPDATE college_info c SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id); UPDATE major_info m SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id); UPDATE class_info c SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id); UPDATE lesson_info l SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id); DELETE FROM dormitory_info WHERE dormitory_id IN ($Ids); COMMIT;" | Out-Null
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

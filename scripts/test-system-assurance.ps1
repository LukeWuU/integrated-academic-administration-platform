$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$RunOK = $false
$CleanupOK = $true
$FixtureReady = $false
$Before = $null
$Id = 'UT' + [guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant()
$Marker = 'SIMS12-' + $Id
$Markup = '<b>' + $Marker + '</b>'
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'Assurance check failed.' }
}
function Sql([string]$Query) {
    $Result = & $Mysql --login-path=sims-local --protocol=TCP --ssl-mode=REQUIRED --batch --skip-force --skip-column-names -D sims -e $Query
    if ($LASTEXITCODE -ne 0) { throw 'Database verification failed.' }
    return ($Result -join "`n")
}
function Snapshot {
    Sql 'SELECT * FROM student_info ORDER BY student_id; SELECT college_id,student_count FROM college_info ORDER BY college_id; SELECT major_id,student_count FROM major_info ORDER BY major_id; SELECT class_id,student_count FROM class_info ORDER BY class_id; SELECT dormitory_id,resident_count FROM dormitory_info ORDER BY dormitory_id; SELECT teacher_id,course_id,class_time,class_id,student_count FROM lesson_info ORDER BY teacher_id,course_id,class_time,class_id; SELECT account_id,username,role_id,enabled,SHA2(password_hash,256) FROM user_account ORDER BY account_id;'
}
function Mismatches {
    Sql 'SELECT (SELECT COUNT(*) FROM college_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id))+(SELECT COUNT(*) FROM major_info m WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id))+(SELECT COUNT(*) FROM class_info c WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id))+(SELECT COUNT(*) FROM dormitory_info d WHERE resident_count<>(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id))+(SELECT COUNT(*) FROM lesson_info l WHERE student_count<>(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id));'
}
function Read-Captcha($Session) {
    throw 'Use the isolated local test runner.'
}
function Get-Token($Page) {
    $Match=[regex]::Match([string]$Page.Content,'name="csrfToken"\s+value="([A-Za-z0-9_-]{43})"')
    if(-not $Match.Success){throw 'CSRF token missing.'}
    return $Match.Groups[1].Value
}
function Request($Session,[string]$Path,[string]$Method='Get',$Body=$null) {
    $Params=@{Uri="$BaseUrl$Path";Method=$Method;WebSession=$Session;UseBasicParsing=$true;TimeoutSec=30;ErrorAction='Stop'}
    if($null -ne $Body){$Params.Body=$Body}
    try {
        $Response=Invoke-WebRequest @Params
        return @{Status=[int]$Response.StatusCode;Content=[string]$Response.Content;Headers=$Response.Headers}
    } catch {
        if($null -eq $_.Exception.Response){throw 'HTTP request did not complete.'}
        $Response=$_.Exception.Response
        try {
            $Headers=@{}
            foreach($Key in $Response.Headers.AllKeys){$Headers[$Key]=$Response.Headers[$Key]}
            return @{Status=[int]$Response.StatusCode;Content='';Headers=$Headers}
        } finally { $Response.Dispose() }
    }
}
function Cookie($Session) {
    $C=$Session.Cookies.GetCookies([uri]"$BaseUrl/students")['JSESSIONID']
    if($null -eq $C -or [string]::IsNullOrEmpty($C.Value)){throw 'Session cookie missing.'}
    return ('JSESSIONID='+$C.Value)
}
function Login([string]$Username) {
    $Credential=Import-Clixml -LiteralPath (Join-Path $Vault "application-$Username.xml")
    $Body=$null
    try {
        if($Credential -isnot [pscredential] -or $Credential.UserName -cne $Username){throw 'Invalid local credential.'}
        $Session=New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $Page=Request $Session '/login'
        $OldCookie=Cookie $Session
        $OldToken=Get-Token $Page
        $Body=@{username=$Username;password=$Credential.GetNetworkCredential().Password;csrfToken=$OldToken;captcha=(Read-Captcha $Session)}
        $Result=Request $Session '/login' 'Post' $Body
        if($Result.Status -ne 200 -or $Result.Content -notmatch 'id="dashboard-panel"'){throw 'Expected authenticated dashboard.'}
        return @{Session=$Session;Page=$Result;OldCookie=$OldCookie;OldToken=$OldToken;Token=(Get-Token $Result)}
    } finally {
        if($null -ne $Body){$Body.Clear()}
        if($Credential -is [pscredential]){$Credential.Password.Dispose()}
    }
}
function HeadersOK($Page) {
    return ($Page.Headers['X-Content-Type-Options'] -eq 'nosniff' -and $Page.Headers['X-Frame-Options'] -eq 'DENY' -and $Page.Headers['Referrer-Policy'] -eq 'no-referrer' -and $Page.Headers['Content-Security-Policy'] -match "frame-ancestors 'none'" -and $Page.Headers['Content-Security-Policy'] -match "form-action 'self'" -and $Page.Headers['Content-Security-Policy'] -match "base-uri 'self'" -and $Page.Headers['Content-Security-Policy'] -match "object-src 'none'")
}
function Encode-Form($Body) {
    return (($Body.GetEnumerator() | ForEach-Object { [uri]::EscapeDataString([string]$_.Key)+'='+[uri]::EscapeDataString([string]$_.Value) }) -join '&')
}
function Invoke-LocalHttpCheck([string]$Mode,[string[]]$Lines) {
    if($BaseUrl -cne 'http://127.0.0.1:18080/student-information-management-system'){throw 'Isolated server required.'}
    if($Mode -notin @('race','load')){throw 'Invalid HTTP helper mode.'}
    $Expected=if($Mode -eq 'race'){4}else{3}
    if($Lines.Count -ne $Expected){throw 'Invalid HTTP helper input count.'}
    for($i=0;$i -lt $Lines.Count;$i++){
        if([string]::IsNullOrEmpty($Lines[$i]) -or $Lines[$i] -notmatch '^[\x20-\x7E]+$'){throw "Invalid HTTP helper input at position $($i+1)."}
        if(($Mode -eq 'load' -or $i -in @(0,2)) -and $Lines[$i] -cnotmatch '^JSESSIONID=[A-Za-z0-9._-]+$'){throw "Invalid session fixture at position $($i+1)."}
    }
    $Start=New-Object System.Diagnostics.ProcessStartInfo
    $Start.FileName=$Java
    $Start.Arguments='--source 17 "'+$LoadSource+'" '+$BaseUrl+' '+$Mode
    $Start.WorkingDirectory=(Get-Location).Path
    $Start.UseShellExecute=$false
    $Start.CreateNoWindow=$true
    $Start.RedirectStandardInput=$true
    $Start.RedirectStandardOutput=$true
    $Start.RedirectStandardError=$true
    $Proc=New-Object System.Diagnostics.Process
    $Proc.StartInfo=$Start
    $Started=$false
    $Bytes=$null
    try {
        $Started=$Proc.Start()
        if(-not $Started){throw 'HTTP helper did not start.'}
        $OutTask=$Proc.StandardOutput.ReadToEndAsync()
        $ErrTask=$Proc.StandardError.ReadToEndAsync()
        # Write ASCII directly to stdin; no PowerShell native pipeline encoding.
        # Session values and form data are never passed as command arguments.
        $Bytes=[Text.Encoding]::ASCII.GetBytes(($Lines -join "`n")+"`n")
        $Stream=$Proc.StandardInput.BaseStream
        $Stream.Write($Bytes,0,$Bytes.Length)
        $Stream.Flush()
        $Stream.Close()
        if(-not $Proc.WaitForExit(720000)){throw 'HTTP helper process timed out.'}
        $Out=$OutTask.GetAwaiter().GetResult()
        $Err=$ErrTask.GetAwaiter().GetResult()
        foreach($Line in ($Out -split '\r?\n')){
            if($Line -match '^(?:\[PASS\] Race helper input validated\.|\[INFO\] Race worker [12] HTTP status: \d{3}|RACE HTTP statuses: \d{3}, \d{3}|LOAD workers=\d+ requests=\d+ errors=\d+ mean_ms=[0-9.]+ p50_ms=[0-9.]+ p95_ms=[0-9.]+ max_ms=[0-9.]+ requests_per_second=[0-9.]+ limit_ms=[0-9.]+|LOCAL HTTP CHECK: (?:PASS|FAIL)|\[ERROR\] (?:Race worker [12] cause: |Read worker cause: |Local HTTP check stopped: )[A-Za-z0-9_.$ >-]+|\[ERROR\] Invalid helper input: (?:race|load) (?:session|form) [123])$'){
                Write-Host $Line
            }
        }
        if(-not [string]::IsNullOrWhiteSpace($Err)){
            Write-Host '[INFO] HTTP helper wrote to stderr; raw output suppressed.'
        }
        return [int]$Proc.ExitCode
    } finally {
        if($null -ne $Bytes){[Array]::Clear($Bytes,0,$Bytes.Length)}
        if($Started -and -not $Proc.HasExited){
            $Proc.Kill()
            $Proc.WaitForExit()
        }
        $Proc.Dispose()
    }
}
function Has-Student($Page,[string]$StudentId) { return $Page.Content.Contains(('data-student-id="'+$StudentId+'"')) }
function Safe-Error($Session) {
    $Request=[System.Net.HttpWebRequest]::Create("$BaseUrl/not-a-real-assurance-resource")
    $Request.CookieContainer=$Session.Cookies; $Request.AllowAutoRedirect=$false; $Request.Timeout=30000
    $Response=$null
    try {
        try {$Response=$Request.GetResponse()} catch [System.Net.WebException] {$Response=$_.Exception.Response; if($null -eq $Response){throw}}
        $Reader=[IO.StreamReader]::new($Response.GetResponseStream())
        try {$Content=$Reader.ReadToEnd()} finally {$Reader.Dispose()}
        return ([int]$Response.StatusCode -eq 404 -and $Content -match 'id="application-error-page"' -and $Content -notmatch 'Apache Tomcat/|Stacktrace|Exception Report|java\.lang\.|SQLState' -and $Response.Headers['Cache-Control'] -match 'no-store')
    } finally {if($null -ne $Response){$Response.Dispose()}}
}
try {
    if($BaseUrl -cne 'http://127.0.0.1:18080/student-information-management-system' -or $env:SIMS_INTEGRATION_CHALLENGE -notmatch '^[A-Z2-9]{4}$'){throw 'Use the isolated local test runner only.'}
    # The existing runner starts this copy with the project root as its working directory.
    $LoadSource=(Resolve-Path 'scripts/support/LocalLoadCheck.java').Path
    $JdkHome=$env:JAVA_HOME
    if(-not $JdkHome){$JdkHome=[Environment]::GetEnvironmentVariable('JAVA_HOME','User')}
    if(-not $JdkHome){$JdkHome=[Environment]::GetEnvironmentVariable('JAVA_HOME','Machine')}
    $Java=Join-Path $JdkHome 'bin\java.exe'
    if(-not (Test-Path -LiteralPath $Java -PathType Leaf)){throw 'JDK missing.'}
    $Before=Snapshot
    if((Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$Id';") -ne '0'){throw 'Fixture collision.'}
    $FixtureReady=$true
    Check 'Initial baseline and derived counts' ((Sql 'SELECT COUNT(*) FROM student_info;') -eq '4' -and (Mismatches) -eq '0')
    $Anon=New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $Page=Request $Anon '/login'
    Check 'Login headers' ($Page.Status -eq 200 -and (HeadersOK $Page) -and $Page.Headers['Cache-Control'] -match 'no-store')
    $InitialCookie=$Anon.Cookies.GetCookies([uri]"$BaseUrl/login")['JSESSIONID']
    Check 'Session cookie has HttpOnly and SameSite=Lax' ($null -ne $InitialCookie -and ([string]$Page.Headers['Set-Cookie']) -match '(?i)(?:^|;\s*)HttpOnly(?:;|$)' -and ([string]$Page.Headers['Set-Cookie']) -match '(?i)(?:^|;\s*)SameSite=Lax(?:;|$)')
    $Css=Request $Anon '/assets/css/interface.css'
    Check 'Static resource security headers' ($Css.Status -eq 200 -and (HeadersOK $Css) -and $Css.Headers['Content-Type'] -match 'text/css')
    $ErrorPage=Request $Anon '/not-a-real-assurance-resource'
    Check 'Error response security headers' ($ErrorPage.Status -eq 404 -and (HeadersOK $ErrorPage))
    Check 'Generic error body and cache control' (Safe-Error $Anon)
    $NoSession=New-Object Microsoft.PowerShell.Commands.WebRequestSession
    Check 'CAPTCHA requires session' ((Request $NoSession '/captcha').Status -eq 404)
    $Image=Request $Anon '/captcha'
    Check 'CAPTCHA response headers and cache' ($Image.Status -eq 200 -and (HeadersOK $Image) -and $Image.Headers['Cache-Control'] -match 'no-store' -and $Image.Headers['Content-Type'] -match 'image/png')
    Check 'Anonymous student page redirects' ((Request $Anon '/students').Content -match 'id="login-panel"')
    Check 'Direct protected JSP denied' ((Request $Anon '/WEB-INF/views/students.jsp').Status -eq 404)
    $A=Login 'admin'; $B=Login 'admin'; $T=Login 'T20240001'; $S=Login 'S20240001'
    Check 'Three-role login and separate administrator sessions' ($A.Page.Status -eq 200 -and $B.Page.Status -eq 200 -and $T.Page.Status -eq 200 -and $S.Page.Status -eq 200 -and (Cookie $A.Session) -cne (Cookie $B.Session))
    Check 'Session identifier renewed at login' ((Cookie $A.Session) -cne $A.OldCookie)
    Check 'CSRF token renewed at login' ($A.Token -cne $A.OldToken)
    Check 'Protected response security headers' ((HeadersOK $A.Page) -and $A.Page.Headers['Cache-Control'] -match 'no-store')
    $StudentPage=Request $A.Session '/students'
    Check 'Positive student list control' ((Has-Student $StudentPage 'S20240001') -and (Has-Student $StudentPage 'S20240004'))
    $Query=[uri]::EscapeDataString("' OR '1'='1")
    $Probe=Request $A.Session "/students?q=$Query"
    Check 'SQL metacharacters treated as literal search' ($Probe.Status -eq 200 -and $Probe.Content -match 'No matching student records' -and -not (Has-Student $Probe 'S20240001'))
    $Probe=Request $A.Session '/students?q=%25'
    Check 'LIKE wildcard treated literally' ($Probe.Status -eq 200 -and $Probe.Content -match 'No matching student records')
    $Probe=Request $A.Session ('/students?q='+('X'*101))
    Check 'Oversized search rejected' ($Probe.Status -eq 400)
    $Probe=Request $A.Session ('/students?q='+[uri]::EscapeDataString($Markup))
    Check 'Reflected markup escaped in search form' ($Probe.Status -eq 200 -and $Probe.Content.Contains('&lt;b&gt;'+$Marker+'&lt;/b&gt;') -and -not $Probe.Content.Contains($Markup))
    Check 'Teacher cross-class detail denied' ((Request $T.Session '/students?id=S20240003').Status -eq 404)
    Check 'Student cross-account detail denied' ((Request $S.Session '/students?id=S20240002').Status -eq 404)
    Check 'Student administrator page denied' ((Request $S.Session '/system/overview').Status -eq 403)
    Check 'Teacher administrator page denied' ((Request $T.Session '/system/overview').Status -eq 403)
    $Body=@{action='create';student_id=$Id;student_name='Assurance Test Student';class_id='CL0001';dormitory_id='D0001';remark=$Markup;enrollment_date='2024-09-01'}
    Check 'Missing CSRF token rejected' ((Request $A.Session '/students' 'Post' $Body).Status -eq 403)
    $Body.csrfToken=$B.Token
    Check 'Cross-session CSRF token rejected' ((Request $A.Session '/students' 'Post' $Body).Status -eq 403)
    $Body.csrfToken=$A.OldToken
    Check 'Pre-login CSRF token rejected' ((Request $A.Session '/students' 'Post' $Body).Status -eq 403)
    $Body.csrfToken=$T.Token
    Check 'Teacher mutation rejected with own token' ((Request $T.Session '/students' 'Post' $Body).Status -eq 403)
    $Body.csrfToken=$S.Token
    Check 'Student mutation rejected with own token' ((Request $S.Session '/students' 'Post' $Body).Status -eq 403)
    Check 'Denied operations created no record' ((Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$Id';") -eq '0')
    $Body.csrfToken=$A.Token
    $First=Encode-Form $Body
    $Body.csrfToken=$B.Token
    $Second=Encode-Form $Body
    $RaceExit=Invoke-LocalHttpCheck -Mode 'race' -Lines @((Cookie $A.Session),$First,(Cookie $B.Session),$Second)
    Check 'Concurrent duplicate creation gives one success and one conflict' ($RaceExit -eq 0)
    Check 'Only one concurrent fixture committed' ((Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$Id';") -eq '1')
    Check 'Derived counts consistent after concurrent write' ((Mismatches) -eq '0')
    $Detail=Request $A.Session "/students?id=$Id"
    Check 'Stored markup escaped in profile detail' ($Detail.Status -eq 200 -and $Detail.Content.Contains('&lt;b&gt;'+$Marker+'&lt;/b&gt;') -and -not $Detail.Content.Contains($Markup))
    $Delete=Request $A.Session '/students' 'Post' @{action='delete';student_id=$Id;csrfToken=$A.Token}
    Check 'Fixture deleted through application' ($Delete.Status -eq 200 -and $Delete.Content -match 'id="student-success"')
    Check 'Exact student baseline restored' ((Snapshot) -ceq $Before)
    # A bounded local read workload uses three authenticated sessions and no new login attempts.
    $LoadExit=Invoke-LocalHttpCheck -Mode 'load' -Lines @((Cookie $A.Session),(Cookie $T.Session),(Cookie $S.Session))
    Check 'All three bounded load profiles meet local targets' ($LoadExit -eq 0)
    # A synthetic nonexistent account is used for login rejection and throttling.
    $ProbeSession=New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $Page=Request $ProbeSession '/login'
    $Bad=Request $ProbeSession '/login' 'Post' @{username="admin' OR '1'='1";password='NotARealPassword-12';csrfToken=(Get-Token $Page);captcha=(Read-Captcha $ProbeSession)}
    Check 'SQL metacharacter login rejected' ($Bad.Status -eq 200 -and $Bad.Content -match 'Invalid username or password' -and $Bad.Content -notmatch 'id="dashboard-panel"')
    $AttemptsOK=$true
    for($i=1;$i -le 6;$i++){
        $Page=Request $ProbeSession '/login'
        $Bad=Request $ProbeSession '/login' 'Post' @{username=$Id;password='NotARealPassword-12';csrfToken=(Get-Token $Page);captcha=(Read-Captcha $ProbeSession)}
        if($i -le 5){$AttemptsOK=$AttemptsOK -and $Bad.Status -eq 200 -and $Bad.Content -match 'Invalid username or password'}
    }
    Check 'Unknown account attempts rejected' $AttemptsOK
    Check 'Sixth account attempt throttled' ($Bad.Status -eq 429 -and [string]$Bad.Headers['Retry-After'] -eq '60')
    Check 'GET logout rejected' ((Request $A.Session '/logout').Status -eq 405)
    Check 'Logout without token rejected' ((Request $A.Session '/logout' 'Post' @{}).Status -eq 403)
    foreach($L in @($A,$B,$T,$S)){
        $Old=Cookie $L.Session
        $Exit=Request $L.Session '/logout' 'Post' @{csrfToken=$L.Token}
        if($Exit.Status -ne 200 -or $Exit.Content -notmatch 'id="login-panel"'){throw 'Logout failed.'}
        $Replay=New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $OldCookie=[System.Net.Cookie]::new('JSESSIONID',$Old.Substring(11),'/student-information-management-system')
        $Replay.Cookies.Add([uri]"$BaseUrl/",$OldCookie)
        if((Request $Replay '/students').Content -notmatch 'id="login-panel"'){throw 'Old session was accepted.'}
    }
    Check 'All four sessions logged out and old identifiers rejected' $true
    Check 'No original student or account data changed' ((Snapshot) -ceq $Before -and (Mismatches) -eq '0')
    $RunOK=$true
} catch {
    Write-Host "[ERROR] Assurance test stopped at line $($_.InvocationInfo.ScriptLineNumber); type: $($_.Exception.GetType().Name)."
} finally {
    if($FixtureReady){
        try {
            if((Sql "SELECT COUNT(*) FROM student_info WHERE student_id='$Id';") -ne '0'){
                $null=Sql "START TRANSACTION; DELETE FROM student_info WHERE student_id='$Id'; UPDATE college_info c SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.college_id=c.college_id); UPDATE major_info m SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id); UPDATE class_info c SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=c.class_id); UPDATE dormitory_info d SET resident_count=(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id); UPDATE lesson_info l SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id); COMMIT;"
            }
            if((Snapshot) -cne $Before){throw 'Baseline differs.'}
            Write-Host '[PASS] Assurance fixture cleanup and baseline comparison completed.'
        } catch {$CleanupOK=$false;Write-Host '[ERROR] Cleanup or baseline comparison failed. Do not rerun until reviewed.'}
    }
    Remove-Variable First,Second,Old,Body,A,B,T,S -ErrorAction SilentlyContinue
}
Write-Host "Total Tests: $script:Total"
Write-Host "Passed: $script:Passed"
Write-Host "Failed: $($script:Total-$script:Passed)"
if(-not $RunOK -or -not $CleanupOK -or $script:Total -ne 43 -or $script:Passed -ne 43){Write-Host 'OVERALL RESULT: FAIL';exit 1}
Write-Host 'OVERALL RESULT: PASS'
exit 0

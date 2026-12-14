$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object "System.Collections.Generic.List[string]"

function Check([string]$Name, [bool]$Success) {
    $script:Total++
    if ($Success) {
        $script:Passed++
        Write-Host "[PASS] $Name" -ForegroundColor Green
    } else {
        Write-Host "[FAIL] $Name" -ForegroundColor Red
    }
}

function New-WebSession {
    New-Object Microsoft.PowerShell.Commands.WebRequestSession
}

function Get-Token($Page) {
    $Match = [regex]::Match([string]$Page.Content, 'name="csrfToken"\s+value="([A-Za-z0-9_-]{43})"')
    if (-not $Match.Success) { throw 'Form security token was not found.' }
    $Match.Groups[1].Value
}

function Read-Captcha($Session) {
    $ImageFile = Join-Path ([System.IO.Path]::GetTempPath()) ("sims-captcha-" + [guid]::NewGuid().ToString('N') + '.png')
    $script:ImageFiles.Add($ImageFile)
    Invoke-WebRequest -Uri "$BaseUrl/captcha" -WebSession $Session -UseBasicParsing -TimeoutSec 30 -OutFile $ImageFile
    Start-Process -FilePath $ImageFile
    $Code = Read-Host 'Enter the four characters in the verification image (not a password)'
    if ($Code -notmatch '^[A-Za-z0-9]{4}$') { throw 'Expected four alphanumeric characters.' }
    return $Code
}

function Get-SessionId($Session) {
    $Cookie = $Session.Cookies.GetCookies([uri]"$BaseUrl/login")['JSESSIONID']
    if ($null -eq $Cookie) { return '' }
    $Cookie.Value
}

function Test-Status($Session, [string]$Path, [string]$Method, $Body, [int]$Expected) {
    $Params = @{
        Uri = "$BaseUrl$Path"; Method = $Method; WebSession = $Session
        UseBasicParsing = $true; ErrorAction = 'Stop'; TimeoutSec = 30
    }
    if ($null -ne $Body) { $Params.Body = $Body }
    try {
        $Result = Invoke-WebRequest @Params
        return ([int]$Result.StatusCode -eq $Expected)
    } catch {
        if ($null -eq $_.Exception.Response) { throw 'HTTP status check could not connect.' }
        return ([int]$_.Exception.Response.StatusCode -eq $Expected)
    }
}

try {
    $Session = New-WebSession
    $Root = Invoke-WebRequest -Uri "$BaseUrl/" -WebSession $Session -UseBasicParsing -TimeoutSec 30
    Check 'Application root opens login' ($Root.StatusCode -eq 200 -and $Root.Content -match 'id="login-panel"')
    $Css = Invoke-WebRequest -Uri "$BaseUrl/assets/css/system.css" -UseBasicParsing -TimeoutSec 30
    Check 'System stylesheet available' ($Css.StatusCode -eq 200 -and $Css.Headers['Content-Type'] -match 'text/css' -and $Css.Content -match '\.login-shell')
    $Anonymous = Invoke-WebRequest -Uri "$BaseUrl/dashboard" -WebSession $Session -UseBasicParsing -TimeoutSec 30
    Check 'Anonymous dashboard access denied' ($Anonymous.Content -match 'id="login-panel"' -and $Anonymous.Content -notmatch 'id="dashboard-panel"')
    Check 'Login response is not cacheable' ($Anonymous.Headers['Cache-Control'] -match 'no-store')
    $Image = Invoke-WebRequest -Uri "$BaseUrl/captcha" -WebSession $Session -UseBasicParsing -TimeoutSec 30
    Check 'Verification image available' ($Image.StatusCode -eq 200 -and $Image.Headers['Content-Type'] -match 'image/png')
    Check 'Verification image is not cacheable' ($Image.Headers['Cache-Control'] -match 'no-store')
    Check 'Verification image requires session' (Test-Status (New-WebSession) '/captcha' 'Get' $null 404)
    $Missing = Invoke-WebRequest -Uri "$BaseUrl/login" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -Body @{
        username = 'admin'; password = 'Invalid-Test-Password-Only'; csrfToken = (Get-Token $Anonymous)
    }
    Check 'Missing verification code rejected' ($Missing.Content -match 'Invalid or expired verification code' -and $Missing.Content -notmatch 'id="dashboard-panel"')
    $Invalid = Invoke-WebRequest -Uri "$BaseUrl/login" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -Body @{
        username = 'admin'; password = 'Invalid-Test-Password-Only'; csrfToken = (Get-Token $Missing); captcha = '!!!!'
    }
    Check 'Invalid verification code rejected' ($Invalid.Content -match 'Invalid or expired verification code' -and $Invalid.Content -notmatch 'id="dashboard-panel"')
    Write-Host 'Verification image for the incorrect password test:'
    $WrongCode = Read-Captcha $Session
    $Wrong = Invoke-WebRequest -Uri "$BaseUrl/login" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -Body @{
        username = 'admin'; password = 'Invalid-Test-Password-Only'; csrfToken = (Get-Token $Invalid); captcha = $WrongCode
    }
    Check 'Incorrect password rejected' ($Wrong.Content -match 'Invalid username or password\.' -and $Wrong.Content -notmatch 'id="dashboard-panel"')
    Check 'Login without CSRF token rejected' (Test-Status $Session '/login' 'Post' @{username='admin'; password='Invalid-Test-Password-Only'} 403)
    Check 'Protected JSP cannot be opened directly' (Test-Status $Session '/WEB-INF/views/dashboard.jsp' 'Get' $null 404)

    $Users = [ordered]@{
        admin = 'ADMINISTRATOR'; T20240001 = 'TEACHER'; T20240002 = 'TEACHER'
        S20240001 = 'STUDENT'; S20240002 = 'STUDENT'; S20240003 = 'STUDENT'; S20240004 = 'STUDENT'
    }
    foreach ($Username in $Users.Keys) {
        $Credential = $null
        $LoginBody = $null
        try {
            $Credential = Import-Clixml -LiteralPath (Join-Path $Vault "application-$Username.xml")
            if ($Credential -isnot [pscredential] -or $Credential.UserName -cne $Username -or $Credential.Password.Length -eq 0) {
                throw 'Invalid local application credential.'
            }
            $Session = New-WebSession
            $Login = Invoke-WebRequest -Uri "$BaseUrl/login" -WebSession $Session -UseBasicParsing -TimeoutSec 30
            $BeforeId = Get-SessionId $Session
            Write-Host "Verification image for $Username"
            $LoginBody = @{
                username = $Username
                password = $Credential.GetNetworkCredential().Password
                csrfToken = (Get-Token $Login)
                captcha = (Read-Captcha $Session)
            }
            $DashboardPage = Invoke-WebRequest -Uri "$BaseUrl/login" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -Body $LoginBody
            $LoginBody.Clear()
            $AfterId = Get-SessionId $Session
            $UserPattern = 'id="current-username">' + [regex]::Escape($Username) + '</dd>'
            $RolePattern = 'id="current-role">' + [regex]::Escape($Users[$Username]) + '</dd>'
            $SignedIn = $DashboardPage.StatusCode -eq 200 -and $DashboardPage.Content -match 'id="dashboard-panel"' -and $DashboardPage.Content -match $UserPattern -and $DashboardPage.Content -match $RolePattern
            Check "Web login: $Username" $SignedIn
            if (-not $SignedIn) { throw 'Expected authenticated dashboard was not returned.' }
            if ($Username -ceq 'admin') {
                Check 'Session identifier renewed after login' ($BeforeId -and $AfterId -and $BeforeId -cne $AfterId)
                Check 'GET logout rejected' (Test-Status $Session '/logout' 'Get' $null 405)
                Check 'Logout without CSRF token rejected' (Test-Status $Session '/logout' 'Post' @{csrfToken='invalid'} 403)
            }
            $LoggedOut = Invoke-WebRequest -Uri "$BaseUrl/logout" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -Body @{csrfToken=(Get-Token $DashboardPage)}
            $Denied = Invoke-WebRequest -Uri "$BaseUrl/dashboard" -WebSession $Session -UseBasicParsing -TimeoutSec 30
            Check "Web logout: $Username" ($LoggedOut.Content -match 'id="login-panel"' -and $Denied.Content -match 'id="login-panel"' -and $Denied.Content -notmatch 'id="dashboard-panel"')
            if ($Username -ceq 'admin') {
                $Replay = New-WebSession
                $OldCookie = [System.Net.Cookie]::new('JSESSIONID', $AfterId, '/student-information-management-system')
                $Replay.Cookies.Add([uri]"$BaseUrl/", $OldCookie)
                $ReplayPage = Invoke-WebRequest -Uri "$BaseUrl/dashboard" -WebSession $Replay -UseBasicParsing -TimeoutSec 30
                Check 'Logged-out session identifier rejected' ($ReplayPage.Content -match 'id="login-panel"' -and $ReplayPage.Content -notmatch 'id="dashboard-panel"')
            }
        } finally {
            if ($null -ne $LoginBody) { $LoginBody.Clear() }
            if ($Credential -is [pscredential]) { $Credential.Password.Dispose() }
        }
    }
    Write-Host "Total Tests: $script:Total"
    Write-Host "Passed: $script:Passed"
    Write-Host "Failed: $($script:Total - $script:Passed)"
    $Success = $script:Total -eq 30 -and $script:Passed -eq 30
    if (-not $Success) { Write-Host 'OVERALL RESULT: FAIL'; exit 1 }
    Write-Host 'OVERALL RESULT: PASS'
} catch {
    # Do not display raw request exceptions, form values, or session identifiers.
    Write-Host "Tests completed: $script:Total; Passed: $script:Passed"
    Write-Host "Error Type: $($_.Exception.GetType().FullName)"
    Write-Host "Script Line: $($_.InvocationInfo.ScriptLineNumber)"
    Write-Host 'OVERALL RESULT: FAIL. Verify the server, verification code, and local credentials.' 
    exit 1
}
 finally {
    foreach ($ImageFile in $script:ImageFiles) {
        Remove-Item -LiteralPath $ImageFile -Force -ErrorAction SilentlyContinue
    }
}

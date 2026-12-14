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
    $Anonymous = Invoke-WebRequest -Uri "$BaseUrl/system/overview" -WebSession (New-WebSession) -UseBasicParsing -TimeoutSec 30
    Check 'Anonymous system access denied' ($Anonymous.Content -match 'id="login-panel"' -and $Anonymous.Content -notmatch 'id="system-overview"')
    $Checks = [ordered]@{
        'Login form username' = 'name="username"'
        'Login form password' = 'name="password"'
        'Login form verification code' = 'name="captcha"'
        'Login form verification image' = '<img[^>]+src="[^"]+/captcha"'
        'Login form refresh link' = 'Refresh code'
        'Login form recovery entry' = 'Forgot username or password'
    }
    foreach ($Name in $Checks.Keys) {
        Check $Name ($Anonymous.Content -match $Checks[$Name])
    }
    $Users = [ordered]@{ admin = 'ADMINISTRATOR'; T20240001 = 'TEACHER'; S20240001 = 'STUDENT' }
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
            Write-Host "Verification image for $Username"
            $LoginBody = @{
                username = $Username
                password = $Credential.GetNetworkCredential().Password
                csrfToken = (Get-Token $Login)
                captcha = (Read-Captcha $Session)
            }
            $DashboardPage = Invoke-WebRequest -Uri "$BaseUrl/login" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -Body $LoginBody
            $LoginBody.Clear()
            $UserPattern = 'id="current-username">' + [regex]::Escape($Username) + '</dd>'
            $RolePattern = 'id="current-role">' + [regex]::Escape($Users[$Username]) + '</dd>'
            $SignedIn = $DashboardPage.Content -match 'id="dashboard-panel"' -and $DashboardPage.Content -match $UserPattern -and $DashboardPage.Content -match $RolePattern
            Check "Authenticated dashboard: $Username" $SignedIn
            if (-not $SignedIn) { throw 'Expected authenticated dashboard was not returned.' }
            Check "Protected page cache control: $Username" ($DashboardPage.Headers['Cache-Control'] -match 'no-store')
            if ($Username -ceq 'admin') {
                Check 'Administrator menu visible' ($DashboardPage.Content -match 'id="system-management-link"')
                $Overview = Invoke-WebRequest -Uri "$BaseUrl/system/overview" -WebSession $Session -UseBasicParsing -TimeoutSec 30
                Check 'Administrator system access allowed' ($Overview.StatusCode -eq 200 -and $Overview.Content -match 'id="system-overview"')
            } else {
                Check "Administrator menu hidden: $Username" ($DashboardPage.Content -notmatch 'id="system-management-link"')
                Check "Direct administrator access denied: $Username" (Test-Status $Session '/system/overview' 'Get' $null 403)
            }
            $LoggedOut = Invoke-WebRequest -Uri "$BaseUrl/logout" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -Body @{csrfToken=(Get-Token $DashboardPage)}
            $Denied = Invoke-WebRequest -Uri "$BaseUrl/system/overview" -WebSession $Session -UseBasicParsing -TimeoutSec 30
            Check "Logout and protected access rejection: $Username" ($LoggedOut.Content -match 'id="login-panel"' -and $Denied.Content -match 'id="login-panel"' -and $Denied.Content -notmatch 'id="system-overview"')
        } finally {
            if ($null -ne $LoginBody) { $LoginBody.Clear() }
            if ($Credential -is [pscredential]) { $Credential.Password.Dispose() }
        }
    }
    Write-Host "Total Tests: $script:Total"
    Write-Host "Passed: $script:Passed"
    Write-Host "Failed: $($script:Total - $script:Passed)"
    if ($script:Total -ne 22 -or $script:Passed -ne 22) { Write-Host 'OVERALL RESULT: FAIL'; exit 1 }
    Write-Host 'OVERALL RESULT: PASS'
} catch {
    Write-Host "Tests completed: $script:Total; Passed: $script:Passed"
    Write-Host "Error Type: $($_.Exception.GetType().FullName)"
    Write-Host "Script Line: $($_.InvocationInfo.ScriptLineNumber)"
    Write-Host 'OVERALL RESULT: FAIL'
    exit 1
} finally {
    foreach ($ImageFile in $script:ImageFiles) {
        Remove-Item -LiteralPath $ImageFile -Force -ErrorAction SilentlyContinue
    }
}

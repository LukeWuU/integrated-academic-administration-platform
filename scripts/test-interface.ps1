$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$script:Total = 0
$script:Passed = 0
function Check([string]$Name,[bool]$OK) {
    $script:Total++
    if ($OK) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'Interface validation failed.' }
}
function Read-Captcha($Session) {
    throw 'Use the isolated local test runner.'
}
function Get-Token($Page) {
    $Match = [regex]::Match([string]$Page.Content,'name="csrfToken"\s+value="([A-Za-z0-9_-]{43})"')
    if (-not $Match.Success) { throw 'Form security token missing.' }
    return $Match.Groups[1].Value
}
function Login([string]$Username) {
    $Credential = Import-Clixml -LiteralPath (Join-Path $Vault "application-$Username.xml")
    $Body = $null
    try {
        if ($Credential -isnot [pscredential] -or $Credential.UserName -cne $Username) { throw 'Invalid local credential.' }
        $Session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $Page = Invoke-WebRequest -Uri "$BaseUrl/login" -WebSession $Session -UseBasicParsing -TimeoutSec 30
        $Body = @{username=$Username;password=$Credential.GetNetworkCredential().Password;csrfToken=(Get-Token $Page);captcha=(Read-Captcha $Session)}
        $Result = Invoke-WebRequest -Uri "$BaseUrl/login" -Method Post -Body $Body -WebSession $Session -UseBasicParsing -TimeoutSec 30
        Check "Login: $Username" ($Result.StatusCode -eq 200 -and $Result.Content -match 'id="dashboard-panel"')
        return @{Session=$Session;Page=$Result}
    } finally {
        if ($null -ne $Body) { $Body.Clear() }
        if ($Credential -is [pscredential]) { $Credential.Password.Dispose() }
    }
}
# Read error responses without relying on PowerShell's error message formatting.
function Test-Error($Session,[string]$Path,[int]$Expected,[string]$Title) {
    $Request = [System.Net.HttpWebRequest]::Create("$BaseUrl$Path")
    $Request.CookieContainer = $Session.Cookies
    $Request.AllowAutoRedirect = $false
    $Request.Timeout = 30000
    $Response = $null
    try {
        try { $Response = $Request.GetResponse() }
        catch [System.Net.WebException] {
            $Response = $_.Exception.Response
            if ($null -eq $Response) { throw }
        }
        $Reader = [System.IO.StreamReader]::new($Response.GetResponseStream())
        try { $Content = $Reader.ReadToEnd() } finally { $Reader.Dispose() }
        return ([int]$Response.StatusCode -eq $Expected -and $Content -match 'id="application-error-page"' -and $Content -match "HTTP $Expected" -and $Content.Contains($Title) -and $Content -notmatch 'Apache Tomcat/|java\.lang\.|Stacktrace|Exception Report' -and $Response.Headers['Cache-Control'] -match 'no-store')
    } finally { if ($null -ne $Response) { $Response.Dispose() } }
}
$Common = [ordered]@{
    '/dashboard'='home-link'; '/account/password'='password-change-link'; '/students'='student-information-link'; '/grades'='grade-information-link'; '/courses'='course-information-link'; '/classes'='class-information-link'; '/dormitories'='dormitory-information-link'; '/status'='status-information-link'; '/moral'='moral-information-link'
}
$AdminOnly = [ordered]@{'/system/overview'='system-management-link';'/system/accounts'='account-management-link';'/system/roles'='role-management-link'}
$OK = $false
try {
    if ($BaseUrl -notmatch '^http://127\.0\.0\.1:18080/') { throw 'Use the isolated local test runner only.' }
    $Anon = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $Page = Invoke-WebRequest -Uri "$BaseUrl/login" -WebSession $Anon -UseBasicParsing -TimeoutSec 30
    Check 'Login uses shared interface stylesheet' ($Page.StatusCode -eq 200 -and $Page.Content -match '/assets/css/interface.css' -and $Page.Content -notmatch 'id="shared-navigation"')
    $Css = Invoke-WebRequest -Uri "$BaseUrl/assets/css/interface.css" -UseBasicParsing -TimeoutSec 30
    Check 'Shared stylesheet served' ($Css.StatusCode -eq 200 -and $Css.Headers['Content-Type'] -match 'text/css' -and $Css.Content -match 'aria-current' -and $Css.Content -match 'max-width: 760px')
    $PrintCss = Invoke-WebRequest -Uri "$BaseUrl/assets/css/status.css" -UseBasicParsing -TimeoutSec 30
    Check 'Print stylesheet served' ($PrintCss.StatusCode -eq 200 -and $PrintCss.Content -match '@media print' -and $PrintCss.Content -match '#academic-detail \.no-print')
    Check 'Missing resource uses safe English error page' (Test-Error $Anon '/missing-interface-resource' 404 'Resource not found')
    Check 'Protected JSP uses safe error page' (Test-Error $Anon '/WEB-INF/views/dashboard.jsp' 404 'Resource not found')
    Check 'Unsupported logout method preserves HTTP 405' (Test-Error $Anon '/logout' 405 'Method not allowed')
    foreach ($Username in @('admin','T20240001','S20240001')) {
        $L = Login $Username
        $Routes = [ordered]@{}
        foreach ($Path in $Common.Keys) { $Routes[$Path] = $Common[$Path] }
        if ($Username -eq 'admin') { foreach ($Path in $AdminOnly.Keys) { $Routes[$Path] = $AdminOnly[$Path] } }
        $Expected = @('home-link')
        if ($Username -eq 'admin') { $Expected += @($AdminOnly.Values) }
        $Expected += @($Common.Values | Where-Object { $_ -ne 'home-link' })
        foreach ($Path in $Routes.Keys) {
            $Page = Invoke-WebRequest -Uri "$BaseUrl$Path" -WebSession $L.Session -UseBasicParsing -TimeoutSec 30
            $Side = [regex]::Match($Page.Content,'(?s)<aside\b[^>]*id="shared-navigation".*?</aside>')
            $Actual = @([regex]::Matches($Side.Value,'<a\b[^>]*\bid="([^\"]+)"') | ForEach-Object { $_.Groups[1].Value })
            $Active = @([regex]::Matches($Side.Value,'<a\b[^>]*\bid="([^\"]+)"[^>]*aria-current="page"') | ForEach-Object { $_.Groups[1].Value })
            $Valid = $Page.StatusCode -eq 200 -and $Side.Success -and ($Actual -join '|') -ceq ($Expected -join '|') -and $Active.Count -eq 1 -and $Active[0] -ceq $Routes[$Path] -and $Page.Content -match '/assets/css/interface.css' -and $Side.Value -match 'name="csrfToken"'
            Check "Consistent navigation: $Username $Path" $Valid
        }
        if ($Username -ne 'admin') {
            Check "Administrator page denied: $Username" (Test-Error $L.Session '/system/overview' 403 'Access denied')
            $Other = if ($Username -eq 'T20240001') { 'S20240003' } else { 'S20240002' }
            Check "Other academic record denied: $Username" (Test-Error $L.Session "/status?id=$Other" 404 'Resource not found')
        }
        $Detail = Invoke-WebRequest -Uri "$BaseUrl/status?id=S20240001" -WebSession $L.Session -UseBasicParsing -TimeoutSec 30
        $Printable = $Detail.StatusCode -eq 200 -and $Detail.Content -match 'id="academic-detail"' -and $Detail.Content -match 'Student Record: S20240001' -and $Detail.Content -match 'class="no-print"'
        if ($Username -eq 'admin') { $Printable = $Printable -and $Detail.Content -match 'class="no-print">Edit Academic Status' -and $Detail.Content -match 'class="no-print">Manage Tuition' }
        Check "Authorized print markup: $Username" $Printable
        $Logout = Invoke-WebRequest -Uri "$BaseUrl/logout" -Method Post -Body @{csrfToken=(Get-Token $Detail)} -WebSession $L.Session -UseBasicParsing -TimeoutSec 30
        Check "Logout: $Username" ($Logout.Content -match 'id="login-panel"')
    }
    $OK = $true
} catch { Write-Host '[ERROR] Interface suite stopped. Review the last reported check.' }
Write-Host "Total Tests: $script:Total"
Write-Host "Passed: $script:Passed"
Write-Host "Failed: $($script:Total-$script:Passed)"
if ($OK -and $script:Total -eq 49 -and $script:Passed -eq 49) { Write-Host 'OVERALL RESULT: PASS'; exit 0 }
Write-Host 'OVERALL RESULT: FAIL'; exit 1

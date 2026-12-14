$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Credential = $null
Push-Location $ProjectRoot
try {
    if (-not $env:CATALINA_HOME) {
        $env:CATALINA_HOME = [Environment]::GetEnvironmentVariable('CATALINA_HOME', 'User')
    }
    if (-not $env:CATALINA_BASE) {
        $env:CATALINA_BASE = [Environment]::GetEnvironmentVariable('CATALINA_BASE', 'User')
    }
    if (-not $env:CATALINA_BASE) { $env:CATALINA_BASE = $env:CATALINA_HOME }
    if (-not $env:CATALINA_BASE -or -not $env:CATALINA_HOME) {
        throw 'Tomcat environment is not configured.'
    }
    if (Get-NetTCPConnection -LocalPort 8080 -State Listen -ErrorAction SilentlyContinue) {
        throw 'Stop the application server before deployment.'
    }
    $App = 'student-information-management-system'
    $War = "target/$App.war"
    $Webapps = Join-Path $env:CATALINA_BASE 'webapps'
    if (-not (Test-Path -LiteralPath $War -PathType Leaf) -or
        -not (Test-Path -LiteralPath $Webapps -PathType Container)) {
        throw 'Build artifact or deployment directory not found.'
    }
    $Entries = @(jar tf $War)
    if ($LASTEXITCODE -ne 0 -or $Entries -notcontains 'WEB-INF/classes/com/sims/controller/LoginServlet.class') {
        throw 'Run mvn clean package before deployment.'
    }
    $Credential = Import-Clixml -LiteralPath (Join-Path $env:LOCALAPPDATA 'SIMS\Credentials\database-sims_app.xml')
    if ($Credential -isnot [pscredential] -or $Credential.UserName -cne 'sims_app' -or $Credential.Password.Length -eq 0) {
        throw 'Invalid local database credential.'
    }
    $env:SIMS_DB_PASSWORD = $Credential.GetNetworkCredential().Password
    $Exploded = Join-Path $Webapps $App
    if (Test-Path -LiteralPath $Exploded) { Remove-Item -LiteralPath $Exploded -Recurse -Force }
    # Clear compiled JSP files from the previous deployment
    $JspWorkDirectory = Join-Path $env:CATALINA_BASE "work\Catalina\localhost\$App"

    if (Test-Path -LiteralPath $JspWorkDirectory) {
        Remove-Item -LiteralPath $JspWorkDirectory -Recurse -Force
        Write-Host "[PASS] Previous JSP compilation cache cleared."
    }

    Copy-Item -LiteralPath $War -Destination (Join-Path $Webapps "$App.war") -Force
    Write-Host '[PASS] Application deployed.'
    Write-Host '[PASS] Local database credential loaded.'
    & (Join-Path $PSScriptRoot 'start-server.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'Application server exited with an error.' }
} finally {
    Remove-Item Env:SIMS_DB_PASSWORD -ErrorAction SilentlyContinue
    if ($Credential -is [pscredential]) { $Credential.Password.Dispose() }
    Pop-Location
    Write-Host 'Temporary database credentials cleared.'
}


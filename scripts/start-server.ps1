$ErrorActionPreference = "Stop"

# Load the Tomcat installation path
if (-not $env:CATALINA_HOME) {
    $env:CATALINA_HOME = [Environment]::GetEnvironmentVariable(
        "CATALINA_HOME", "User"
    )
}

if (-not $env:CATALINA_HOME) {
    throw "CATALINA_HOME is not configured."
}

if (-not $env:CATALINA_BASE) {
    $env:CATALINA_BASE = [Environment]::GetEnvironmentVariable(
        "CATALINA_BASE", "User"
    )
}

if (-not $env:CATALINA_BASE) {
    $env:CATALINA_BASE = $env:CATALINA_HOME
}

$Catalina = Join-Path $env:CATALINA_HOME "bin\catalina.bat"

if (-not (Test-Path $Catalina)) {
    throw "Tomcat startup script was not found."
}

# Check the HTTP port
if (Get-NetTCPConnection -LocalPort 8080 -State Listen -ErrorAction SilentlyContinue) {
    throw "Port 8080 is already in use."
}

# Configure the console and server log language
chcp 65001 | Out-Null
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()

$env:CATALINA_OPTS = "-Duser.language=en -Duser.country=US"

Write-Host "Starting the application server..."
Write-Host "HTTP Port: 8080"

& $Catalina run

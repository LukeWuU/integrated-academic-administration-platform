param(
    [Parameter(Mandatory = $true)]
    [string]$MainClass
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot

$CredentialPath = Join-Path `
    $env:LOCALAPPDATA `
    "SIMS\Credentials\database-sims_app.xml"

$Credential = $null

Push-Location $ProjectRoot

try {

    # Verify the local credential file
    if (-not (Test-Path -LiteralPath $CredentialPath -PathType Leaf)) {
        throw "Local database credential was not found."
    }

    # Load the encrypted database credential
    $Credential = Import-Clixml -LiteralPath $CredentialPath

    if ($Credential -isnot [System.Management.Automation.PSCredential]) {
        throw "Invalid database credential."
    }

    if ($Credential.UserName -cne "sims_app") {
        throw "Unexpected database username."
    }

    # Configure temporary runtime credentials
    $env:SIMS_DB_PASSWORD = $Credential.GetNetworkCredential().Password

    if ([string]::IsNullOrEmpty($env:SIMS_DB_PASSWORD)) {
        throw "Database password is empty."
    }

    Write-Host "[PASS] Local database credential loaded."

    # Configure the Java classpath
    $ClassPath = "target/test-classes;target/classes;target/student-information-management-system/WEB-INF/lib/*"

    # Execute the Java program
    & java -cp $ClassPath $MainClass

    if ($LASTEXITCODE -ne 0) {
        throw "Java program execution failed."
    }

    Write-Host "[PASS] Java program completed successfully."

}
finally {

    # Remove temporary runtime credentials
    Remove-Item Env:SIMS_DB_PASSWORD -ErrorAction SilentlyContinue

    if ($null -ne $Credential) {
        if ($Credential -is [System.Management.Automation.PSCredential]) {
            $Credential.Password.Dispose()
        }
    }

    Pop-Location

    Write-Host "Temporary database credentials cleared."
}

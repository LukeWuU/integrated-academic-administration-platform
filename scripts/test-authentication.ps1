$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Users = @('admin', 'T20240001', 'T20240002', 'S20240001', 'S20240002', 'S20240003', 'S20240004')
Push-Location $ProjectRoot
try {
    if (-not (Test-Path 'target/test-classes/com/sims/service/AuthenticationCheck.class')) {
        throw 'Run mvn clean package before authentication testing.'
    }
    for ($Index = 0; $Index -lt $Users.Count; $Index++) {
        $Username = $Users[$Index]
        $Path = Join-Path $Vault "application-$Username.xml"
        $Credential = Import-Clixml -LiteralPath $Path
        if ($Credential -isnot [pscredential]) { throw 'Invalid credential type.' }
        try {
            if ($Credential.UserName -cne $Username -or $Credential.Password.Length -eq 0) {
                throw "Invalid local credential for $Username."
            }
            [Environment]::SetEnvironmentVariable("SIMS_AUTH_TEST_PASSWORD_$($Index + 1)",
                $Credential.GetNetworkCredential().Password, 'Process')
        } finally { $Credential.Password.Dispose() }
    }
    Write-Host '[PASS] Local application credentials loaded.'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\scripts\run-database-java.ps1' -MainClass 'com.sims.service.AuthenticationCheck'
    if ($LASTEXITCODE -ne 0) { throw 'Authentication verification failed.' }
} finally {
    for ($Index = 1; $Index -le $Users.Count; $Index++) {
        [Environment]::SetEnvironmentVariable("SIMS_AUTH_TEST_PASSWORD_$Index", $null, 'Process')
    }
    Pop-Location
    Write-Host 'Temporary application credentials cleared.'
}

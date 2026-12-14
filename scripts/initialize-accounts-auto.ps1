$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Users = @('admin', 'T20240001', 'T20240002', 'S20240001', 'S20240002', 'S20240003', 'S20240004')
$DbFile = Join-Path $Vault 'database-sims_app.xml'
$CompleteFile = Join-Path $Vault 'accounts-initialized.ok'
$ClassPath = 'target/test-classes;target/classes;target/student-information-management-system/WEB-INF/lib/*'

function New-LocalPassword {
    $Bytes = New-Object byte[] 24
    $Random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $Random.GetBytes($Bytes)
        return [Convert]::ToBase64String($Bytes)
    }
    finally {
        [Array]::Clear($Bytes, 0, $Bytes.Length)
        $Random.Dispose()
    }
}

function Read-LocalCredential([string]$Path, [string]$Username) {
    $Credential = Import-Clixml -LiteralPath $Path
    if ($Credential -isnot [System.Management.Automation.PSCredential] -or
        $Credential.UserName -cne $Username -or $Credential.Password.Length -eq 0) {
        throw "Invalid local credential file for $Username."
    }
    return $Credential
}

Push-Location $ProjectRoot
try {
    if (-not (Test-Path 'target/test-classes/com/sims/AccountBootstrap.class') -or
        -not (Test-Path 'target/test-classes/com/sims/DatabaseConnectionCheck.class') -or
        -not (Test-Path 'target/student-information-management-system/WEB-INF/lib/mysql-connector-j-26.10.0.jar')) {
        throw 'Run mvn clean package before account initialization.'
    }

    if (Test-Path -LiteralPath $CompleteFile) {
        throw 'Account initialization has already completed. Do not initialize again.'
    }

    New-Item -ItemType Directory -Path $Vault -Force | Out-Null
    $NewDbCredential = -not (Test-Path -LiteralPath $DbFile)
    if ($NewDbCredential) {
        $Secret = Read-Host 'Enter the existing sims_app database password (not root)' -AsSecureString
        if ($Secret.Length -eq 0) { throw 'Database password must not be empty.' }
        $DbCredential = [pscredential]::new('sims_app', $Secret)
    } else {
        $DbCredential = Read-LocalCredential $DbFile 'sims_app'
    }
    $env:SIMS_DB_PASSWORD = $DbCredential.GetNetworkCredential().Password

    # Verify database access before storing the database credential.
    & java -cp $ClassPath com.sims.DatabaseConnectionCheck
    if ($LASTEXITCODE -ne 0) {
        throw 'Database verification failed. Check the existing database credential.'
    }
    if ($NewDbCredential) {
        $DbCredential | Export-Clixml -LiteralPath $DbFile -NoClobber
    }
    Write-Host '[PASS] Local database credential available.'

    # Never replace saved application passwords during an initialization attempt.
    $Seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    [void]$Seen.Add($env:SIMS_DB_PASSWORD)
    for ($Index = 0; $Index -lt $Users.Count; $Index++) {
        $Username = $Users[$Index]
        $Path = Join-Path $Vault "application-$Username.xml"
        if (Test-Path -LiteralPath $Path) {
            $Credential = Read-LocalCredential $Path $Username
            $Password = $Credential.GetNetworkCredential().Password
            if ($Password.Length -lt 15 -or $Password.Length -gt 128 -or
                [string]::IsNullOrWhiteSpace($Password) -or -not $Seen.Add($Password)) {
                throw "Invalid or duplicate stored password for $Username."
            }
        } else {
            do { $Password = New-LocalPassword } until ($Seen.Add($Password))
            $Secure = ConvertTo-SecureString -String $Password -AsPlainText -Force
            try {
                $Credential = [pscredential]::new($Username, $Secure)
                $Credential | Export-Clixml -LiteralPath $Path -NoClobber
            } finally { $Secure.Dispose() }
        }
        [Environment]::SetEnvironmentVariable("SIMS_BOOTSTRAP_PASSWORD_$($Index + 1)", $Password, 'Process')
        $Password = $null
        $Credential = $null
        Write-Host "[PASS] Local application credential ready: $Username"
    }
    $Seen.Clear()
    Write-Host 'Starting account initialization with stored credentials...'
    & java -cp $ClassPath com.sims.AccountBootstrap
    if ($LASTEXITCODE -ne 0) {
        throw 'Account initialization or verification failed. Keep the saved credentials and inspect the database before retrying.'
    }
    New-Item -ItemType File -Path $CompleteFile -ErrorAction Stop | Out-Null
    Write-Host '[PASS] Automatic account initialization completed.'
    Write-Host "Credential directory: $Vault"
    Write-Host 'Database credentials: 1'
    Write-Host 'Application credentials: 7'
}
finally {
    Remove-Item Env:SIMS_DB_PASSWORD -ErrorAction SilentlyContinue
    for ($Index = 1; $Index -le $Users.Count; $Index++) {
        [Environment]::SetEnvironmentVariable("SIMS_BOOTSTRAP_PASSWORD_$Index", $null, 'Process')
    }
    if ($null -ne $DbCredential) { $DbCredential.Password.Dispose() }
    if ($null -ne $Seen) { $Seen.Clear() }
    $Password = $null
    $Credential = $null
    Pop-Location
    Write-Host 'Temporary credentials cleared.'
}

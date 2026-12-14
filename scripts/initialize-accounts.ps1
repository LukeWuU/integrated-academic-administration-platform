$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot

function Read-PrivateValue([string]$Prompt) {
    $Secret = Read-Host $Prompt -AsSecureString
    $Pointer = [IntPtr]::Zero
    try {
        $Pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secret)
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($Pointer)
    }
    finally {
        if ($Pointer -ne [IntPtr]::Zero) {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($Pointer)
        }
        $Secret.Dispose()
    }
}

$Users = @("admin", "T20240001", "T20240002", "S20240001", "S20240002", "S20240003", "S20240004")
$ClassPath = "target/test-classes;target/classes;target/student-information-management-system/WEB-INF/lib/*"
$Password = $null
$Confirmation = $null
try {
    if (-not (Test-Path "target/test-classes/com/sims/AccountBootstrap.class")) {
        throw "Account initialization program has not been compiled."
    }
    if (-not (Test-Path "target/student-information-management-system/WEB-INF/lib/mysql-connector-j-26.10.0.jar")) {
        throw "MySQL JDBC driver was not found."
    }
    $env:SIMS_DB_PASSWORD = Read-PrivateValue "Enter the sims_app database password (not root)"
    if ([string]::IsNullOrEmpty($env:SIMS_DB_PASSWORD)) {
        throw "Database password must not be empty."
    }
    Write-Host "Create distinct application passwords and save them in your password manager."
    for ($Index = 0; $Index -lt $Users.Count; $Index++) {
        do {
            $Password = Read-PrivateValue "New application password for $($Users[$Index]) (15-128 characters)"
            $Confirmation = Read-PrivateValue "Confirm application password for $($Users[$Index])"
            $Valid = -not [string]::IsNullOrWhiteSpace($Password) -and
                $Password.Length -ge 15 -and $Password.Length -le 128 -and
                [string]::Equals($Password, $Confirmation, [StringComparison]::Ordinal) -and
                (-not [string]::Equals($Password, $env:SIMS_DB_PASSWORD, [StringComparison]::Ordinal))
            for ($Previous = 1; $Previous -le $Index; $Previous++) {
                $PreviousValue = [Environment]::GetEnvironmentVariable("SIMS_BOOTSTRAP_PASSWORD_$Previous", "Process")
                if ([string]::Equals($Password, $PreviousValue, [StringComparison]::Ordinal)) {
                    $Valid = $false
                }
            }
            $PreviousValue = $null
            $Confirmation = $null
            if (-not $Valid) {
                Write-Host "Password must be distinct, valid in length, and match its confirmation." -ForegroundColor Yellow
                $Password = $null
            }
        } until ($Valid)
        [Environment]::SetEnvironmentVariable("SIMS_BOOTSTRAP_PASSWORD_$($Index + 1)", $Password, "Process")
        $Password = $null
    }
    & java -cp $ClassPath com.sims.AccountBootstrap
    if ($LASTEXITCODE -ne 0) {
        throw "Account initialization or verification failed. Inspect the database state before retrying."
    }
}
finally {
    Remove-Item Env:SIMS_DB_PASSWORD -ErrorAction SilentlyContinue
    for ($Index = 1; $Index -le $Users.Count; $Index++) {
        [Environment]::SetEnvironmentVariable("SIMS_BOOTSTRAP_PASSWORD_$Index", $null, "Process")
    }
    $Password = $null
    $Confirmation = $null
    Pop-Location
    Write-Host "Temporary credentials cleared."
}

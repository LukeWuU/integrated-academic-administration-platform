$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot

Push-Location $ProjectRoot

$SecurePassword = $null
$PasswordPointer = [IntPtr]::Zero

try {

    $ClassPath = "target/test-classes;target/classes;target/student-information-management-system/WEB-INF/lib/*"

    if (-not (Test-Path "target/test-classes/com/sims/DatabaseIntegrityCheck.class")) {
        throw "Database integrity test program has not been compiled."
    }

    if (-not (Test-Path "target/student-information-management-system/WEB-INF/lib/mysql-connector-j-26.10.0.jar")) {
        throw "MySQL JDBC driver was not found."
    }

    $SecurePassword = Read-Host `
        "Enter the sims_app database password (not root)" `
        -AsSecureString

    $PasswordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR(
        $SecurePassword
    )

    $env:SIMS_DB_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR(
        $PasswordPointer
    )

    if ([string]::IsNullOrEmpty($env:SIMS_DB_PASSWORD)) {
        throw "Database password must not be empty."
    }

    Write-Host "Database runtime configuration loaded."

    & java -cp $ClassPath com.sims.DatabaseIntegrityCheck

    if ($LASTEXITCODE -ne 0) {
        throw "Database integrity verification failed."
    }

}
finally {

    Remove-Item Env:SIMS_DB_PASSWORD -ErrorAction SilentlyContinue

    if ($PasswordPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR(
            $PasswordPointer
        )
    }

    if ($null -ne $SecurePassword) {
        $SecurePassword.Dispose()
    }

    Pop-Location

    Write-Host "Temporary database credentials cleared."
}

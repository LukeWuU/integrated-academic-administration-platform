$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot

Push-Location $ProjectRoot

try {

    $ClassPath = "target/test-classes;target/classes"

    $TestClass =
        "target/test-classes/com/sims/PasswordSecurityCheck.class"

    if (-not (Test-Path $TestClass)) {

        throw "Password security test program has not been compiled."
    }

    Write-Host "Starting password security verification..."

    & java -cp $ClassPath com.sims.PasswordSecurityCheck

    if ($LASTEXITCODE -ne 0) {

        throw "Password security verification failed."
    }

    Write-Host "Password security verification completed successfully."

}
finally {

    Pop-Location
}

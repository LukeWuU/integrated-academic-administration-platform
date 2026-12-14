[CmdletBinding()]
param(
    [ValidateSet('All','Management','Authentication','Session','Students','Grades','Courses','Classes','Dormitories','Status','Moral','Interface','Assurance')]
    [string]$Suite = 'All'
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$App = 'student-information-management-system'
$Port = 18080
$BaseUrl = "http://127.0.0.1:$Port/$App"
$ProductionWar = Join-Path $ProjectRoot "target/$App.war"
$Source = Join-Path $ProjectRoot 'src/main/java/com/sims/controller/CaptchaChallenge.java'
$VaultPath = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials\database-sims_app.xml'
$TempRoot = Join-Path ([IO.Path]::GetTempPath()) ('SIMS-Integration-' + [guid]::NewGuid().ToString('N'))
$Credential = $null
$ServerProcess = $null
$OriginalWarHash = $null
$OverallSuccess = $false
$TempCreated = $false
$CleanupSuccess = $true

function Assert-PortFree([int]$Number) {
    if (Get-NetTCPConnection -LocalPort $Number -State Listen -ErrorAction SilentlyContinue) {
        throw "Port $Number is in use. Stop the existing server before testing."
    }
}

function Stop-TestServer {
    if ($null -ne $script:ServerProcess) {
        $script:ServerProcess.Refresh()
        if (-not $script:ServerProcess.HasExited) {
            Stop-Process -Id $script:ServerProcess.Id -Force -ErrorAction Stop
            if (-not $script:ServerProcess.WaitForExit(15000)) {
                throw 'The temporary server did not stop.'
            }
        }
        $script:ServerProcess.Dispose()
        $script:ServerProcess = $null
    }
}

function New-TestCode {
    $Alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'
    $Rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $Bytes = New-Object byte[] 1
    $Code = ''
    try {
        $Limit = 256 - (256 % $Alphabet.Length)
        while ($Code.Length -lt 4) {
            $Rng.GetBytes($Bytes)
            if ([int]$Bytes[0] -lt $Limit) {
                $Code += $Alphabet[([int]$Bytes[0] % $Alphabet.Length)]
            }
        }
        return $Code
    } finally { $Rng.Dispose() }
}

try {
    Push-Location $ProjectRoot
    $LocationPushed = $true
    Assert-PortFree 8080
    Assert-PortFree $Port
    # Resolve all Java tools from the same JDK, not from multiple PATH entries.
    $JdkHome = $env:JAVA_HOME
    if (-not $JdkHome) {
        $JdkHome = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'User')
    }
    if (-not $JdkHome) {
        $JdkHome = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'Machine')
    }
    if (-not $JdkHome) { throw 'JAVA_HOME is missing. Configure it to point to the JDK directory.' }
    $Java = Join-Path $JdkHome 'bin\java.exe'
    $Javac = Join-Path $JdkHome 'bin\javac.exe'
    $Jar = Join-Path $JdkHome 'bin\jar.exe'
    foreach ($ToolPath in @($Java, $Javac, $Jar)) {
        if (-not (Test-Path -LiteralPath $ToolPath -PathType Leaf)) {
            throw "Required JDK tool not found: $ToolPath"
        }
    }
    Write-Host "[PASS] JDK tools resolved from: $JdkHome"
    $TomcatHome = $env:CATALINA_HOME
    if (-not $TomcatHome) { $TomcatHome = [Environment]::GetEnvironmentVariable('CATALINA_HOME','User') }
    if (-not $TomcatHome) { throw 'CATALINA_HOME is missing.' }
    $Bootstrap = Join-Path $TomcatHome 'bin\bootstrap.jar'
    $Juli = Join-Path $TomcatHome 'bin\tomcat-juli.jar'
    foreach ($Path in @($ProductionWar,$Source,$VaultPath,$Bootstrap,$Juli)) {
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Required file not found: $Path" }
    }
    $Credential = Import-Clixml -LiteralPath $VaultPath
    if ($Credential -isnot [pscredential] -or $Credential.UserName -cne 'sims_app' -or $Credential.Password.Length -eq 0) {
        throw 'Invalid local database credential.'
    }
    $OriginalWarHash = (Get-FileHash -LiteralPath $ProductionWar -Algorithm SHA256).Hash
    $OriginalSource = Get-Content -LiteralPath $Source -Raw
    $FactoryPattern = '(?ms)^    static CaptchaChallenge create\(long now\) \{.*?^    \}'
    $FactoryMatches = [regex]::Matches($OriginalSource,$FactoryPattern)
    if ($FactoryMatches.Count -ne 1) { throw 'Expected challenge factory not found; review the test fixture.' }
    $FactoryMatch = $FactoryMatches[0]
    $Scripts = [ordered]@{
        Management = 'test-system-management.ps1'
        Authentication = 'test-web-authentication.ps1'
        Session = 'test-session-management.ps1'
        Students = 'test-student-information.ps1'
        Grades = 'test-grade-information.ps1'
        Courses = 'test-course-information.ps1'
        Classes = 'test-class-information.ps1'
        Dormitories = 'test-dormitory-information.ps1'
        Status = 'test-status-information.ps1'
        Moral = 'test-moral-information.ps1'
        Interface = 'test-interface.ps1'
        Assurance = 'test-system-assurance.ps1'
    }
    $Selected = if ($Suite -eq 'All') { @($Scripts.Keys) } else { @($Suite) }
    $null = New-Item -ItemType Directory -Path $TempRoot
    $TempCreated = $true
    Write-Host '[PASS] Local integration test prerequisites verified.'
    foreach ($Name in $Selected) {
        Assert-PortFree $Port
        $Instance = Join-Path $TempRoot $Name
        foreach ($Folder in @('conf','logs','temp','work','webapps','classes','source')) {
            $null = New-Item -ItemType Directory -Path (Join-Path $Instance $Folder) -Force
        }
        $Conf = Join-Path $Instance 'conf'
        Get-ChildItem -LiteralPath (Join-Path $TomcatHome 'conf') -File | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $Conf
        }
        # The test connector is restricted to loopback and has no shutdown listener.
        $ServerXml = @"
<?xml version="1.0" encoding="UTF-8"?>
<Server port="-1">
  <Service name="Catalina">
    <Connector address="127.0.0.1" port="$Port" protocol="org.apache.coyote.http11.Http11NioProtocol" connectionTimeout="20000" />
    <Engine name="Catalina" defaultHost="localhost">
      <Host name="localhost" appBase="webapps" unpackWARs="true" autoDeploy="false" deployOnStartup="true" />
    </Engine>
  </Service>
</Server>
"@
        Set-Content -LiteralPath (Join-Path $Conf 'server.xml') -Value $ServerXml -Encoding ASCII
        # Only the challenge generator in the temporary WAR is deterministic.
        # The original comparison, expiration, session and single-use checks remain intact.
        $Code = New-TestCode
        $Replacement = "    static CaptchaChallenge create(long now) {`r`n        return new CaptchaChallenge(`"$Code`", now);`r`n    }"
        $TestSource = $OriginalSource.Substring(0,$FactoryMatch.Index) + $Replacement + $OriginalSource.Substring($FactoryMatch.Index+$FactoryMatch.Length)
        $SourceFile = Join-Path $Instance 'source\CaptchaChallenge.java'
        $Classes = Join-Path $Instance 'classes'
        Set-Content -LiteralPath $SourceFile -Value $TestSource -Encoding ASCII
        & $Javac --release 17 -d $Classes $SourceFile
        if ($LASTEXITCODE -ne 0) { throw 'Temporary challenge fixture compilation failed.' }
        $TestWar = Join-Path $Instance "webapps\$App.war"
        Copy-Item -LiteralPath $ProductionWar -Destination $TestWar
        $Overlay = Join-Path $Instance 'overlay\WEB-INF\classes\com\sims\controller'
        $null = New-Item -ItemType Directory -Path $Overlay -Force
        Copy-Item -LiteralPath (Join-Path $Classes 'com\sims\controller\CaptchaChallenge.class') -Destination $Overlay
        & $Jar uf $TestWar -C (Join-Path $Instance 'overlay') 'WEB-INF/classes/com/sims/controller/CaptchaChallenge.class'
        if ($LASTEXITCODE -ne 0) { throw 'Temporary WAR creation failed.' }
        # Copy the existing HTTP tests; do not change the original scripts.
        $ScriptPath = Join-Path $ProjectRoot ('scripts\' + $Scripts[$Name])
        $ScriptText = Get-Content -LiteralPath $ScriptPath -Raw
        $OriginalUrl = "http://localhost:8080/$App"
        if (-not $ScriptText.Contains($OriginalUrl)) { throw 'Expected original test URL not found.' }
        $ScriptText = $ScriptText.Replace($OriginalUrl,$BaseUrl)
        $ReaderMatches = [regex]::Matches($ScriptText,'(?ms)^function Read-Captcha\(\$Session\)\s*\{.*?^\}')
        if ($ReaderMatches.Count -ne 1) { throw 'Expected test challenge reader not found.' }
        $Reader = $ReaderMatches[0]
        $NewReader = @'
function Read-Captcha($Session) {
    $Image = Invoke-WebRequest -Uri "$BaseUrl/captcha" -WebSession $Session -UseBasicParsing -TimeoutSec 30
    if ($Image.StatusCode -ne 200 -or $Image.Headers['Content-Type'] -notmatch 'image/png') {
        throw 'Verification image is unavailable.'
    }
    if ($env:SIMS_INTEGRATION_CHALLENGE -notmatch '^[A-Z2-9]{4}$') {
        throw 'Local integration challenge is missing.'
    }
    return $env:SIMS_INTEGRATION_CHALLENGE
}
'@
        $ScriptText = $ScriptText.Substring(0,$Reader.Index) + $NewReader + $ScriptText.Substring($Reader.Index+$Reader.Length)
        $Tokens = $null; $ParseErrors = $null
        [System.Management.Automation.Language.Parser]::ParseInput($ScriptText,[ref]$Tokens,[ref]$ParseErrors) | Out-Null
        if (@($ParseErrors).Count -ne 0) { throw 'Temporary test script syntax validation failed.' }
        $TestScript = Join-Path $Instance $Scripts[$Name]
        Set-Content -LiteralPath $TestScript -Value $ScriptText -Encoding ASCII
        $JavaArguments = @(
            '"-Djava.awt.headless=true"',
            '"-Duser.language=en"',
            '"-Duser.country=US"',
            '"-Djava.util.logging.manager=org.apache.juli.ClassLoaderLogManager"',
            ('"-Djava.util.logging.config.file={0}"' -f (Join-Path $Conf 'logging.properties')),
            ('"-Dcatalina.home={0}"' -f $TomcatHome),
            ('"-Dcatalina.base={0}"' -f $Instance),
            ('"-Djava.io.tmpdir={0}"' -f (Join-Path $Instance 'temp')),
            '-cp', ('"{0};{1}"' -f $Bootstrap,$Juli),
            'org.apache.catalina.startup.Bootstrap','start'
        )
        $env:SIMS_DB_PASSWORD = $Credential.GetNetworkCredential().Password
        try {
            $ServerProcess = Start-Process -FilePath $Java -ArgumentList $JavaArguments -WorkingDirectory $Instance -RedirectStandardOutput (Join-Path $Instance 'server-out.log') -RedirectStandardError (Join-Path $Instance 'server-error.log') -WindowStyle Hidden -PassThru
        } finally { Remove-Item Env:SIMS_DB_PASSWORD -ErrorAction SilentlyContinue }
        try {
            $Ready = $false
            for ($i=0; $i -lt 60; $i++) {
                $ServerProcess.Refresh()
                if ($ServerProcess.HasExited) { throw 'Temporary Tomcat exited before startup.' }
                try {
                    $Probe = Invoke-WebRequest -Uri "$BaseUrl/login" -UseBasicParsing -TimeoutSec 2
                    if ($Probe.StatusCode -eq 200 -and $Probe.Content -match 'id="login-panel"') { $Ready = $true; break }
                } catch { }
                Start-Sleep -Seconds 1
            }
            if (-not $Ready) { throw 'Temporary Tomcat did not become ready.' }
            $Listeners = @(Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction Stop)
            if (@($Listeners | Where-Object { $_.OwningProcess -ne $ServerProcess.Id -or $_.LocalAddress -ne '127.0.0.1' }).Count -ne 0) {
                throw 'Unexpected listener detected; refusing to run the tests.'
            }
            Write-Host "[PASS] Isolated local server ready: $Name"
            $env:SIMS_INTEGRATION_CHALLENGE = $Code
            try {
                & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $TestScript
                if ($LASTEXITCODE -ne 0) { throw "$Name integration tests failed." }
            } finally { Remove-Item Env:SIMS_INTEGRATION_CHALLENGE -ErrorAction SilentlyContinue }
        } catch {
            if ($Name -in @('Students','Grades','Courses','Classes','Dormitories','Status','Moral','Interface','Assurance')) {
                # Report only exception identifiers and source locations; do not print response bodies or credentials.
                Write-Host '[INFO] Module server diagnostics:'
                try {
                    $LogFiles = @(
                        Get-Item -LiteralPath (Join-Path $Instance 'server-out.log'), (Join-Path $Instance 'server-error.log') -ErrorAction SilentlyContinue
                        Get-ChildItem -LiteralPath (Join-Path $Instance 'logs') -Filter '*.log' -File -ErrorAction SilentlyContinue
                    )
                    $Pattern = 'Student page SQL failure: SQLState=(?:[A-Za-z0-9]{5}|null), vendorCode=-?\d+|Student page state failure: [A-Za-z0-9_.$]+|(?:[A-Za-z_][A-Za-z0-9_]*\.)+(?:[A-Za-z0-9_$]*Exception|[A-Za-z0-9_$]*Error)\b|(?:students\.jsp|students_jsp\.java)\s*[:(]\s*(?:line:\s*)?\d+(?:\s*,\s*column:\s*\d+)?'
                    $DiagnosticMatches = foreach ($LogFile in $LogFiles) {
                        Select-String -LiteralPath $LogFile.FullName -Pattern $Pattern -AllMatches -ErrorAction SilentlyContinue | ForEach-Object {
                            $_.Matches | ForEach-Object { $_.Value }
                        }
                    }
                    $DiagnosticMatches = @($DiagnosticMatches | Select-Object -Unique)
                    if ($DiagnosticMatches.Count -eq 0) {
                        Write-Host '[INFO] No matching exception identifiers found in server logs.'
                    } else {
                        $DiagnosticMatches | Select-Object -First 30 | ForEach-Object { Write-Host "[DIAGNOSTIC] $_" }
                    }
                } catch { Write-Host '[INFO] Server diagnostics could not be read.' }
            }
            throw
        } finally { Stop-TestServer }
        Write-Host "[PASS] $Name suite completed; temporary server stopped."
    }
    if ((Get-FileHash -LiteralPath $ProductionWar -Algorithm SHA256).Hash -cne $OriginalWarHash) { throw 'Original WAR changed unexpectedly.' }
    Write-Host '[PASS] Original WAR unchanged.'
    $OverallSuccess = $true
} catch {
    Write-Host "[ERROR] $($_.Exception.Message)"
} finally {
    Remove-Item Env:SIMS_DB_PASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:SIMS_INTEGRATION_CHALLENGE -ErrorAction SilentlyContinue
    try { Stop-TestServer } catch { $CleanupSuccess = $false; Write-Host '[ERROR] Stop the temporary server before continuing.' }
    if ($Credential -is [pscredential]) { $Credential.Password.Dispose() }
    if ($TempCreated -and $CleanupSuccess) {
        try { Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction Stop }
        catch { $CleanupSuccess = $false; Write-Host "[ERROR] Temporary directory cleanup failed: $TempRoot" }
    }
    if ($LocationPushed) { Pop-Location }
    if ($CleanupSuccess) { Write-Host '[PASS] Temporary test artifacts and runtime credentials cleared.' }
}
if (-not $OverallSuccess -or -not $CleanupSuccess) { Write-Host 'AUTOMATED WEB TESTS: FAIL'; exit 1 }
Write-Host 'AUTOMATED WEB TESTS: PASS'
exit 0

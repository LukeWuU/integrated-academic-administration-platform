[CmdletBinding()]
param(
    [switch]$Reviewed,
    [switch]$SyntheticDatabaseConfirmed,
    [ValidatePattern('\Av[0-9]+\.[0-9]+\.[0-9]+-demo\z')]
    [string]$Version = 'v1.0.1-demo'
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
if (-not $SyntheticDatabaseConfirmed) { throw 'Confirm this is the isolated synthetic local database before running mutating tests.' }
if (-not $Reviewed) { throw 'Complete the manual staged-content and history review first, then use -Reviewed.' }
Push-Location $Root
try {
    $Status = @(git status --porcelain)
    if ($LASTEXITCODE -ne 0 -or $Status.Count -ne 0) { throw 'Commit the reviewed source and resolve all untracked or modified files before packaging.' }
    $Commit = [string](git rev-parse HEAD)
    if ($LASTEXITCODE -ne 0 -or $Commit -notmatch '^[0-9a-f]{40,64}$') { throw 'No valid release commit.' }
    & (Join-Path $PSScriptRoot 'audit-release.ps1')
    if (Get-NetTCPConnection -LocalPort 8080,8443,18080 -State Listen -ErrorAction SilentlyContinue) { throw 'Stop local application and test servers before packaging.' }
    & mvn clean package
    if ($LASTEXITCODE -ne 0) { throw 'Maven build failed.' }
    $War = 'target/student-information-management-system.war'
    if (-not (Test-Path -LiteralPath $War -PathType Leaf)) { throw 'WAR not found.' }
    $Jar = Join-Path $env:JAVA_HOME 'bin\jar.exe'
    $Entries = @(& $Jar tf $War)
    if ($LASTEXITCODE -ne 0) { throw 'WAR inspection failed.' }
    foreach ($Name in @('WEB-INF/classes/com/sims/controller/CaptchaChallenge.class','WEB-INF/classes/com/sims/controller/SecurityHeadersFilter.class','META-INF/context.xml')) { if ($Entries -cnotcontains $Name) { throw "WAR entry missing: $Name" } }
    if (@($Entries | Where-Object { $_ -match '(^|/)(LocalLoadCheck|ReleaseHttpCheck)\.class$|\.p12$|\.key$|\.sql$|database-sims_app\.xml$' }).Count -gt 0) { throw 'Unexpected private or test artifact in WAR. Review before proceeding.' }
    $TestedHash = (Get-FileHash -LiteralPath $War -Algorithm SHA256).Hash
    Write-Host 'Running the accepted assurance suite against the synthetic local database.'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'run-system-assurance.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'Final assurance run failed. No release package created.' }
    if ((Get-FileHash -LiteralPath $War -Algorithm SHA256).Hash -cne $TestedHash) { throw 'Tested WAR changed.' }
    $Status = @(git status --porcelain)
    if ($LASTEXITCODE -ne 0 -or $Status.Count -ne 0) { throw 'Build or test changed the working tree.' }
    $Out = Join-Path $env:LOCALAPPDATA ('SIMS\Releases\' + $Version + '-' + $Commit.Substring(0,12) + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
    $null = New-Item -ItemType Directory -Path $Out -Force
    $SourceName = 'iaap-' + $Version + '-source.zip'
    $Source = Join-Path $Out $SourceName
    & git archive --format=zip "--output=$Source" $Commit
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $Source)) { throw 'Source archive creation failed.' }
    Copy-Item -LiteralPath $War -Destination (Join-Path $Out 'student-information-management-system.war')
    if ((Get-FileHash -LiteralPath (Join-Path $Out 'student-information-management-system.war')).Hash -cne $TestedHash) { throw 'Packaged WAR does not match tested WAR.' }
    $Commit | Set-Content -LiteralPath (Join-Path $Out 'COMMIT.txt') -Encoding ASCII
    $Files = @($SourceName,'student-information-management-system.war','COMMIT.txt')
    $Files | ForEach-Object { $Hash = Get-FileHash -LiteralPath (Join-Path $Out $_) -Algorithm SHA256; "$($Hash.Hash.ToLowerInvariant())  $_" } | Set-Content -LiteralPath (Join-Path $Out 'SHA256SUMS.txt') -Encoding ASCII
    Get-Content -LiteralPath (Join-Path $Out 'SHA256SUMS.txt')
    Write-Host "Release directory: $Out"
    Write-Host 'LOCAL RELEASE PACKAGE: PASS - publication not performed.'
} finally { Pop-Location }

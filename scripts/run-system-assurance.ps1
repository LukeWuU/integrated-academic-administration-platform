$ErrorActionPreference='Stop'
$ProjectRoot=Split-Path -Parent $PSScriptRoot
$ReportDir=Join-Path $env:LOCALAPPDATA ('SIMS\Reports\subset-12-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
$OK=$false
$SnapshotPath=Join-Path $ReportDir 'private-data-snapshot.sql'
$Results=New-Object 'System.Collections.Generic.List[object]'
function Read-Counts([string]$File,[int]$Groups,[int]$Expected){
    $Text=Get-Content -LiteralPath $File -Raw
    $T=@([regex]::Matches($Text,'(?m)^Total Tests:\s*(\d+)\s*$')|ForEach-Object{[int]$_.Groups[1].Value})
    $P=@([regex]::Matches($Text,'(?m)^Passed:\s*(\d+)\s*$')|ForEach-Object{[int]$_.Groups[1].Value})
    $F=@([regex]::Matches($Text,'(?m)^Failed:\s*(\d+)\s*$')|ForEach-Object{[int]$_.Groups[1].Value})
    if($T.Count -ne $Groups -or $P.Count -ne $Groups -or $F.Count -ne $Groups){throw 'Expected test count summaries were not found.'}
    for($i=0;$i -lt $Groups;$i++){if($T[$i] -ne $P[$i] -or $F[$i] -ne 0){throw 'Test counts indicate a failure.'}}
    $Sum=($T|Measure-Object -Sum).Sum
    if($Sum -ne $Expected){throw "Unexpected test count: $Sum (expected $Expected)."}
    return [int]$Sum
}
function Get-DataHash {
    $Dump='C:\Program Files\MySQL\MySQL Server 8.4\bin\mysqldump.exe'
    if(-not (Test-Path -LiteralPath $Dump -PathType Leaf)){throw 'MySQL backup client missing.'}
    try {
        & $Dump --login-path=sims-local --protocol=TCP --ssl-mode=REQUIRED --single-transaction --skip-lock-tables --no-tablespaces --set-gtid-purged=OFF --no-create-info --skip-triggers --order-by-primary --skip-extended-insert --skip-add-locks --skip-disable-keys --skip-comments --skip-dump-date --hex-blob "--result-file=$SnapshotPath" sims
        if($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $SnapshotPath) -or (Get-Item -LiteralPath $SnapshotPath).Length -eq 0){throw 'Data baseline export failed.'}
        return (Get-FileHash -LiteralPath $SnapshotPath -Algorithm SHA256).Hash
    } finally {
        if(Test-Path -LiteralPath $SnapshotPath){Remove-Item -LiteralPath $SnapshotPath -Force -ErrorAction Stop}
    }
}
try{
    Push-Location $ProjectRoot; $Pushed=$true
    $null=New-Item -ItemType Directory -Path $ReportDir -Force
    Write-Host "Report directory: $ReportDir"
    if(Get-NetTCPConnection -LocalPort 8080,18080 -State Listen -ErrorAction SilentlyContinue){throw 'Stop application and test servers before testing.'}
    $JdkHome=$env:JAVA_HOME
    if(-not $JdkHome){$JdkHome=[Environment]::GetEnvironmentVariable('JAVA_HOME','User')}
    if(-not $JdkHome){$JdkHome=[Environment]::GetEnvironmentVariable('JAVA_HOME','Machine')}
    $Java=Join-Path $JdkHome 'bin\java.exe'
    $War='target/student-information-management-system.war'
    $Lib='target/student-information-management-system/WEB-INF/lib'
    foreach($Path in @($Java,$War,$Lib,'target/test-classes','target/classes')){if(-not (Test-Path -LiteralPath $Path)){throw "Build prerequisite missing: $Path"}}
    $Hash=(Get-FileHash -LiteralPath $War).Hash
    $DataHash=Get-DataHash
    Write-Host '[PASS] Ordered database data baseline recorded.'
    $Classpath="target/test-classes;target/classes;$Lib/*"
    $Policies=[ordered]@{
        'com.sims.controller.LoginSecurityCheck'=16
        'com.sims.controller.SessionPolicyCheck'=17
        'com.sims.service.ManagementPolicyCheck'=20
        'com.sims.service.StudentPolicyCheck'=20
        'com.sims.service.GradePolicyCheck'=22
        'com.sims.service.CoursePolicyCheck'=24
        'com.sims.service.ClassPolicyCheck'=20
        'com.sims.service.DormitoryPolicyCheck'=28
        'com.sims.service.StatusPolicyCheck'=33
        'com.sims.service.MoralPolicyCheck'=34
    }
    foreach($Class in $Policies.Keys){
        $File=Join-Path $ReportDir (($Class.Split('.')[-1])+'.log')
        Write-Host "========== $Class =========="
        & $Java -cp $Classpath $Class | Tee-Object -FilePath $File
        if($LASTEXITCODE -ne 0){throw "Policy test failed: $Class"}
        $N=Read-Counts $File 1 $Policies[$Class]
        $Results.Add([pscustomobject]@{Group=$Class.Split('.')[-1];Tests=$N;Passed=$N;Failed=0})
    }
    $WebLog=Join-Path $ReportDir 'web-regression.log'
    Write-Host '========== All 12 web suites =========='
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'run-automated-web-tests.ps1') | Tee-Object -FilePath $WebLog
    if($LASTEXITCODE -ne 0){throw 'Web regression failed.'}
    $N=Read-Counts $WebLog 12 590
    $AfterHash=Get-DataHash
    if($AfterHash -cne $DataHash){throw 'Database data differs from baseline; review before rerunning.'}
    Write-Host '[PASS] Ordered database data unchanged after all suites.'
    @(('Before: '+$DataHash),('After: '+$AfterHash))|Set-Content -LiteralPath (Join-Path $ReportDir 'database-integrity.txt') -Encoding UTF8
    $Results.Add([pscustomobject]@{Group='All web suites';Tests=$N;Passed=$N;Failed=0})
    if((Get-FileHash -LiteralPath $War).Hash -cne $Hash){throw 'Production WAR changed during testing.'}
    if(Get-NetTCPConnection -LocalPort 18080 -State Listen -ErrorAction SilentlyContinue){throw 'Temporary test listener still exists.'}
    if((Test-Path Env:SIMS_DB_PASSWORD) -or (Test-Path Env:SIMS_INTEGRATION_CHALLENGE)){throw 'Unexpected credential variables in this process.'}
    $Total=($Results|Measure-Object Tests -Sum).Sum
    if($Total -ne 824){throw "Unexpected comprehensive test count: $Total"}
    $Results|Export-Csv -LiteralPath (Join-Path $ReportDir 'summary.csv') -NoTypeInformation -Encoding UTF8
    $Results|Format-Table -AutoSize
    $LoadLines=@(Select-String -LiteralPath $WebLog -Pattern '^LOAD ' | ForEach-Object {$_.Line})
    if($LoadLines.Count -ne 3){throw 'Expected three performance profiles.'}
    $LoadLines|Set-Content -LiteralPath (Join-Path $ReportDir 'performance.txt') -Encoding UTF8
    @("Total Tests: $Total","Passed: $Total",'Failed: 0','OVERALL RESULT: PASS','Scope: Automated checks only. Backup/restore and browser review are separate.','Performance: local four-student fixture; not production capacity.')|Set-Content -LiteralPath (Join-Path $ReportDir 'result.txt') -Encoding UTF8
    Write-Host "Total Tests: $Total"
    Write-Host "Passed: $Total"
    Write-Host 'Failed: 0'
    $OK=$true
} catch {
    Write-Host "[ERROR] $($_.Exception.Message)"
    if(Test-Path -LiteralPath $ReportDir){'OVERALL RESULT: FAIL OR INCOMPLETE'|Set-Content -LiteralPath (Join-Path $ReportDir 'result.txt') -Encoding UTF8}
} finally {
    if($Pushed){Pop-Location}
    Write-Host "Report directory: $ReportDir"
}
if(-not $OK){Write-Host 'SYSTEM ASSURANCE: FAIL';exit 1}
Write-Host 'SYSTEM ASSURANCE: PASS'
exit 0

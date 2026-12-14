$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
Push-Location $Root
try {
    $Tracked = @(git -c core.quotepath=false ls-files)
    if ($LASTEXITCODE -ne 0 -or $Tracked.Count -eq 0) { throw 'No indexed files. Stage reviewed source first.' }
    $Forbidden = @($Tracked | Where-Object {
        $_ -match '(^|/)(target|\.idea|\.vscode|credentials|backups|reports|\.git)(/|$)' -or
        $_ -match '(^|/)(\.mylogin\.cnf|accounts-initialized\.ok|database-sims_app\.xml|application-[^/]+\.xml|sims-full\.sql|private-data-snapshot\.sql)$' -or
        ($_ -match '(^|/)\.env(\.|$)' -and $_ -notmatch '(^|/)\.env\.example$') -or
        $_ -match '\.(class|war|jar|zip|log|mp4|p12|pfx|jks|key|pem|crt|cer)$' -or $_ -match '^"'
    })
    if ($Forbidden.Count -gt 0) { $Forbidden | ForEach-Object { Write-Host "[BLOCK] $_" }; throw 'Forbidden or unsupported indexed path.' }
    $Required = @('pom.xml','README.md','.gitignore','scripts/run-system-assurance.ps1','scripts/start-release-demo.ps1','docs/TEST-REPORT.md','docs/generated/tables.tsv','docs/generated/columns.tsv','docs/generated/role-permissions.tsv','src/main/webapp/WEB-INF/web.xml')
    foreach ($Name in $Required) { if ($Tracked -cnotcontains $Name) { throw "Missing indexed release file: $Name" } }
    foreach ($Sample in @('target/probe.war','private/sims-full.sql','private/database-sims_app.xml','private/application-admin.xml','private/test.p12','private/.env','private/test.log')) {
        git check-ignore --no-index -q -- $Sample
        if ($LASTEXITCODE -ne 0) { throw "Ignore rule missing for: $Sample" }
    }
    Write-Host "[PASS] Indexed path checks: $($Tracked.Count) files."
    $Pattern = 'BEGIN [A-Z ]*PRIVATE KEY|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[A-Z0-9]{16}|(password|passwd|secret|token|api[_-]?key)[[:space:]]*[:=]|IDENTIFIED[[:space:]]+BY|INSERT[[:space:]]+INTO.*user_account|https?://[^ /]+:[^ /]+@'
    $Candidates = @(git grep --cached -I -l -i -E -e $Pattern --)
    $Code = $LASTEXITCODE
    if ($Code -gt 1) { throw 'Indexed content scan could not run.' }
    Write-Host "Review candidate files privately: $($Candidates.Count)"
    $Candidates | ForEach-Object { Write-Host "[REVIEW] $_" }
    Write-Host 'PATH AUDIT: PASS; MANUAL CONTENT REVIEW REQUIRED.'
    Write-Host 'This is not a complete secret scan. Review SQL seeds, configs, history, binary assets and all staged content before committing or publishing.'
} finally { Pop-Location }

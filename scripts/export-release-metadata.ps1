$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$Report = Join-Path $env:LOCALAPPDATA ('SIMS\Reports\subset-13-metadata-' + [guid]::NewGuid().ToString('N'))
if (-not (Test-Path -LiteralPath $Mysql -PathType Leaf)) { throw 'MySQL client not found.' }
$null = New-Item -ItemType Directory -Path $Report
$ArgsList = @('--login-path=sims-local','--protocol=TCP','--ssl-mode=REQUIRED','--default-character-set=utf8mb4','--batch','-D','sims')
$Queries = [ordered]@{
    'tables.tsv' = "SELECT TABLE_NAME, ENGINE, TABLE_COLLATION FROM information_schema.TABLES WHERE TABLE_SCHEMA='sims' AND TABLE_TYPE='BASE TABLE' ORDER BY TABLE_NAME"
    'columns.tsv' = "SELECT TABLE_NAME, ORDINAL_POSITION, COLUMN_NAME, COLUMN_TYPE, IS_NULLABLE, COLUMN_KEY, EXTRA FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='sims' ORDER BY TABLE_NAME, ORDINAL_POSITION"
    'keys.tsv' = "SELECT TABLE_NAME, CONSTRAINT_NAME, ORDINAL_POSITION, COLUMN_NAME, REFERENCED_TABLE_NAME, REFERENCED_COLUMN_NAME FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA='sims' ORDER BY TABLE_NAME, CONSTRAINT_NAME, ORDINAL_POSITION"
    'indexes.tsv' = "SELECT TABLE_NAME, INDEX_NAME, NON_UNIQUE, SEQ_IN_INDEX, COLUMN_NAME, SUB_PART, INDEX_TYPE FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='sims' ORDER BY TABLE_NAME, INDEX_NAME, SEQ_IN_INDEX"
    'foreign-key-rules.tsv' = "SELECT TABLE_NAME, CONSTRAINT_NAME, REFERENCED_TABLE_NAME, UPDATE_RULE, DELETE_RULE FROM information_schema.REFERENTIAL_CONSTRAINTS WHERE CONSTRAINT_SCHEMA='sims' ORDER BY TABLE_NAME, CONSTRAINT_NAME"
    'checks.tsv' = "SELECT t.TABLE_NAME,t.CONSTRAINT_NAME,c.CHECK_CLAUSE FROM information_schema.TABLE_CONSTRAINTS t JOIN information_schema.CHECK_CONSTRAINTS c ON c.CONSTRAINT_SCHEMA=t.CONSTRAINT_SCHEMA AND c.CONSTRAINT_NAME=t.CONSTRAINT_NAME WHERE t.TABLE_SCHEMA='sims' AND t.CONSTRAINT_TYPE='CHECK' ORDER BY t.TABLE_NAME,t.CONSTRAINT_NAME"
    'role-permissions.tsv' = 'SELECT role_id, permission_id FROM role_permission ORDER BY role_id, permission_id'
    'permissions.tsv' = 'SELECT permission_id, permission_name FROM permission_info ORDER BY permission_id'
    'roles.tsv' = 'SELECT role_id, role_name, account_type FROM role_info ORDER BY role_id'
}
$SavedEncoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
    foreach ($Name in $Queries.Keys) {
        $Rows = @(& $Mysql @ArgsList -e $Queries[$Name])
        if ($LASTEXITCODE -ne 0 -or $Rows.Count -lt 1) { throw "Metadata query failed: $Name" }
        $Rows | Set-Content -LiteralPath (Join-Path $Report $Name) -Encoding UTF8
        Write-Host "[PASS] $Name : $($Rows.Count - 1) data row(s)"
    }
    $Inventory = @(Get-ChildItem -LiteralPath (Join-Path $Root 'database') -File -Recurse | Sort-Object FullName | ForEach-Object { $_.FullName.Substring($Root.Length+1).Replace('\','/') })
    $Inventory | Set-Content -LiteralPath (Join-Path $Report 'database-files.txt') -Encoding UTF8
    $Expected = @{ 'tables.tsv'=29; 'roles.tsv'=3; 'permissions.tsv'=24; 'role-permissions.tsv'=28 }
    foreach ($Name in $Expected.Keys) {
        if (@(Get-Content -LiteralPath (Join-Path $Report $Name)).Count -ne ($Expected[$Name]+1)) { throw "Unexpected baseline count: $Name" }
    }
    $Markdown = New-Object 'System.Collections.Generic.List[string]'
    $Markdown.Add('# Database data dictionary and role catalog')
    $Markdown.Add('')
    $Markdown.Add('Generated from live schema metadata. No business data rows or credential values are included. Default values are omitted; see reviewed DDL for complete definitions.')
    foreach ($Name in $Queries.Keys) {
        $Lines = @(Get-Content -LiteralPath (Join-Path $Report $Name) -Encoding UTF8)
        $Markdown.Add('')
        $Markdown.Add('## ' + [IO.Path]::GetFileNameWithoutExtension($Name))
        $Markdown.Add('')
        foreach ($Index in 0..($Lines.Count-1)) {
            $Cells = @($Lines[$Index].Split("`t") | ForEach-Object { $_.Replace('|','\|').Replace('<','&lt;').Replace('>','&gt;') })
            $Markdown.Add('| ' + ($Cells -join ' | ') + ' |')
            if ($Index -eq 0) { $Markdown.Add('| ' + ((@('---') * $Cells.Count) -join ' | ') + ' |') }
        }
    }
    $Markdown | Set-Content -LiteralPath (Join-Path $Report 'DATA-DICTIONARY.md') -Encoding UTF8
    Write-Host '[PASS] Metadata baseline counts match.' 
    Write-Host "Metadata directory: $Report"
    Write-Host 'METADATA EXPORT: PASS - review before publication.'
} finally { [Console]::OutputEncoding = $SavedEncoding }

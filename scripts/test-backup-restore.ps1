[CmdletBinding()]
param([string]$AdminUser='root')
$ErrorActionPreference='Stop'
$Bin='C:\Program Files\MySQL\MySQL Server 8.4\bin'
$Mysql=Join-Path $Bin 'mysql.exe'
$Dump=Join-Path $Bin 'mysqldump.exe'
$Editor=Join-Path $Bin 'mysql_config_editor.exe'
$RunId=[guid]::NewGuid().ToString('N').Substring(0,12)
$LoginPath='sims-backup-'+$RunId
$Restore='sims_restore_'+$RunId
$Source='sims'
$Dir=Join-Path $env:LOCALAPPDATA ('SIMS\Backups\subset-12-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+$RunId)
$Created=$false; $LoginCreated=$false; $OK=$false; $CleanupOK=$true
$Scratch=Join-Path $Dir 'verification'
function Assert-Native([string]$Label,[int]$Code){if($Code -ne 0){throw "$Label failed (exit $Code)."}}
function Query([string]$Statement){
    $Result=& $Mysql @Connection --batch --skip-column-names --skip-force -e $Statement
    Assert-Native 'Database query' $LASTEXITCODE
    return ($Result -join "`n")
}
function Dump-File([string]$Database,[string]$File,[string[]]$Extra){
    & $Dump @Connection --single-transaction --skip-lock-tables --no-tablespaces --set-gtid-purged=OFF --no-create-db --skip-comments --skip-dump-date @Extra "--result-file=$File" $Database
    Assert-Native 'Database export' $LASTEXITCODE
    if(-not (Test-Path -LiteralPath $File -PathType Leaf) -or (Get-Item -LiteralPath $File).Length -eq 0){throw 'Dump file is missing or empty.'}
}
try {
    if($AdminUser -notmatch '^[A-Za-z0-9_]{1,32}$'){throw 'Invalid administrator user name.'}
    foreach($Tool in @($Mysql,$Dump,$Editor)){if(-not (Test-Path -LiteralPath $Tool -PathType Leaf)){throw "Required MySQL tool missing: $Tool"}}
    if(Get-NetTCPConnection -LocalPort 8080,18080 -State Listen -ErrorAction SilentlyContinue){throw 'Stop application and test servers before backup.'}
    if($Restore -notmatch '^sims_restore_[a-f0-9]{12}$' -or $Restore -ceq $Source){throw 'Invalid restore database name.'}
    $null=New-Item -ItemType Directory -Path $Dir,$Scratch -Force
    Write-Host 'Enter the existing MySQL administrator password once for backup and restore (not the application password).'
    # A unique temporary login path avoids passwords in command arguments or transcripts.
    $LoginCreated=$true
    & $Editor set "--login-path=$LoginPath" --host=127.0.0.1 --port=3306 "--user=$AdminUser" --password
    Assert-Native 'Temporary administrator login path' $LASTEXITCODE
    $Connection=@('--no-defaults',"--login-path=$LoginPath",'--host=127.0.0.1','--port=3306','--protocol=TCP','--ssl-mode=REQUIRED')
    $Identity=Query 'SELECT CURRENT_USER();'
    if([string]::IsNullOrWhiteSpace($Identity)){throw 'Administrator connection unavailable.'}
    Write-Host '[PASS] Temporary administrative connection established.'
    $Schema=Query "SELECT DEFAULT_CHARACTER_SET_NAME,DEFAULT_COLLATION_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$Source';"
    $Parts=$Schema -split "`t"
    if($Parts.Count -ne 2 -or $Parts[0] -notmatch '^[A-Za-z0-9_]+$' -or $Parts[1] -notmatch '^[A-Za-z0-9_]+$'){throw 'Source schema configuration unavailable.'}
    $Tables=[int](Query "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='$Source' AND TABLE_TYPE='BASE TABLE';")
    if($Tables -ne 29){throw "Expected 29 base tables; found $Tables."}
    $Objects=Query "SELECT (SELECT COUNT(*) FROM information_schema.VIEWS WHERE TABLE_SCHEMA='$Source'),(SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA='$Source'),(SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA='$Source'),(SELECT COUNT(*) FROM information_schema.EVENTS WHERE EVENT_SCHEMA='$Source');"
    Write-Host "Database objects (views, triggers, routines, events): $Objects"
    $Backup=Join-Path $Dir 'sims-full.sql'
    Dump-File $Source $Backup @('--routines','--events','--triggers','--hex-blob','--order-by-primary')
    Write-Host '[PASS] Full logical schema/data backup created.'
    Write-Host "Backup file: $Backup"
    Write-Host "Backup bytes: $((Get-Item -LiteralPath $Backup).Length)"
    Write-Host "Backup SHA256: $((Get-FileHash -LiteralPath $Backup -Algorithm SHA256).Hash)"
    # Do not execute programmable or schema-qualified objects on the original server.
    if($Objects -ne "0`t0`t0`t0"){throw 'Full dump retained. Restore requires a separate MySQL instance because programmable objects or views exist.'}
    $External=[int](Query "SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA='$Source' AND REFERENCED_TABLE_SCHEMA IS NOT NULL AND REFERENCED_TABLE_SCHEMA<>'$Source';")
    if($External -ne 0){throw 'Cross-schema references detected. Use a separate MySQL instance for restore.'}
    $NonTransactional=[int](Query "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='$Source' AND TABLE_TYPE='BASE TABLE' AND ENGINE<>'InnoDB';")
    if($NonTransactional -ne 0){throw 'Non-InnoDB tables need a separate consistent backup procedure.'}
    $NoPrimary=[int](Query "SELECT COUNT(*) FROM information_schema.TABLES t WHERE t.TABLE_SCHEMA='$Source' AND t.TABLE_TYPE='BASE TABLE' AND NOT EXISTS (SELECT 1 FROM information_schema.TABLE_CONSTRAINTS c WHERE c.TABLE_SCHEMA=t.TABLE_SCHEMA AND c.TABLE_NAME=t.TABLE_NAME AND c.CONSTRAINT_TYPE='PRIMARY KEY');")
    if($NoPrimary -ne 0){throw 'Deterministic comparison requires primary keys on every table.'}
    # The positional database export must not contain database switching or source-schema-qualified object names.
    if(Select-String -LiteralPath $Backup -Pattern '(?i)^\s*(?:/\*!\d+\s+)?(?:USE\s|(?:CREATE|DROP|ALTER)\s+(?:DATABASE|SCHEMA)\s)|`sims`\s*\.' -Quiet){throw 'Unsafe schema-qualified dump statement detected; no restore attempted.'}
    $Existing=[int](Query "SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$Restore';")
    if($Existing -ne 0){throw 'Restore database name collision.'}
    $null=Query "CREATE DATABASE $Restore CHARACTER SET $($Parts[0]) COLLATE $($Parts[1]);"
    $Created=$true
    Write-Host '[PASS] New isolated restore schema created.'
    $Out=Join-Path $Scratch 'restore-out.txt';$Err=Join-Path $Scratch 'restore-error.txt'
    $Process=Start-Process -FilePath $Mysql -ArgumentList ($Connection+@('--binary-mode','--skip-force',"--database=$Restore")) -RedirectStandardInput $Backup -RedirectStandardOutput $Out -RedirectStandardError $Err -PassThru -Wait -WindowStyle Hidden
    try {Assert-Native 'Isolated restore' $Process.ExitCode} finally {$Process.Dispose()}
    Write-Host '[PASS] Backup imported into the isolated schema.'
    $RestoredTables=[int](Query "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='$Restore' AND TABLE_TYPE='BASE TABLE';")
    if($RestoredTables -ne $Tables){throw 'Restored table count differs.'}
    Write-Host "[PASS] Restored base tables: $RestoredTables/$Tables"
    $SchemaA=Join-Path $Scratch 'source-schema.sql';$SchemaB=Join-Path $Scratch 'restore-schema.sql'
    Dump-File $Source $SchemaA @('--no-data','--skip-triggers')
    Dump-File $Restore $SchemaB @('--no-data','--skip-triggers')
    if((Get-FileHash -LiteralPath $SchemaA).Hash -cne (Get-FileHash -LiteralPath $SchemaB).Hash){throw 'Restored schema differs from source schema.'}
    Write-Host '[PASS] All table definitions match.'
    $DataA=Join-Path $Scratch 'source-data.sql';$DataB=Join-Path $Scratch 'restore-data.sql'
    $DataOptions=@('--no-create-info','--skip-triggers','--order-by-primary','--skip-extended-insert','--skip-add-locks','--skip-disable-keys','--hex-blob')
    Dump-File $Source $DataA $DataOptions
    Dump-File $Restore $DataB $DataOptions
    if((Get-FileHash -LiteralPath $DataA).Hash -cne (Get-FileHash -LiteralPath $DataB).Hash){throw 'Restored table data differs from source data.'}
    Write-Host '[PASS] Ordered table data matches by SHA256.'
    $OK=$true
} catch {Write-Host "[ERROR] $($_.Exception.Message)"}
finally {
    if($Created){
        try {
            if($Restore -notmatch '^sims_restore_[a-f0-9]{12}$' -or $Restore -ceq $Source){throw 'Cleanup safety guard.'}
            $null=Query "DROP DATABASE $Restore;"
            if((Query "SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$Restore';") -ne '0'){throw 'Restore schema still exists.'}
            Write-Host '[PASS] Temporary restore schema removed.'
        } catch {$CleanupOK=$false;Write-Host "[ERROR] Review temporary schema cleanup: $Restore"}
    }
    if($LoginCreated){
        try {& $Editor remove "--login-path=$LoginPath";Assert-Native 'Temporary login path cleanup' $LASTEXITCODE;Write-Host '[PASS] Temporary administrator login path removed.'}
        catch {$CleanupOK=$false;Write-Host "[ERROR] Remove temporary login path: $LoginPath"}
    }
    if($OK -and $CleanupOK -and (Test-Path -LiteralPath $Scratch)){
        try {Remove-Item -LiteralPath $Scratch -Recurse -Force;Write-Host '[PASS] Temporary verification files removed.'}
        catch {$CleanupOK=$false;Write-Host '[ERROR] Verification file cleanup failed.'}
    }
}
if(-not $OK -or -not $CleanupOK){Write-Host 'BACKUP AND RESTORE: FAIL OR BLOCKED';exit 1}
Write-Host 'BACKUP AND RESTORE: PASS'
exit 0

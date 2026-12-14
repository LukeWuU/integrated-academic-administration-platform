$ErrorActionPreference = 'Stop'
$BaseUrl = 'http://localhost:8080/student-information-management-system'
$Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
$Mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe'
$script:Total = 0
$script:Passed = 0
$script:ImageFiles = New-Object 'System.Collections.Generic.List[string]'
$Suffix = [guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant()
$Fixture = "UT$Suffix"
$Role = "TEST_$Suffix"
$FixtureReserved = $false
$Baseline = $null
$AdminCredential = $null
$TeacherCredential = $null
$AdminSecret = $null
$TeacherSecret = $null
$InitialSecret = $null
$ChangedSecret = $null
$ResetSecret = $null
$Failed = $false

function Check([string]$Name,[bool]$Success) {
    $script:Total++
    if ($Success) { $script:Passed++; Write-Host "[PASS] $Name" -ForegroundColor Green }
    else { Write-Host "[FAIL] $Name" -ForegroundColor Red; throw 'A required test failed.' }
}
function Sql([string]$Query) {
    $Result = & $Mysql --login-path=sims-local --protocol=TCP --ssl-mode=REQUIRED --batch --skip-force --skip-column-names -D sims -e $Query
    if ($LASTEXITCODE -ne 0) { throw 'Database verification command failed.' }
    return ($Result -join "`n")
}
function Snapshot {
    # Capture a private comparison value; never print credential hashes.
    Sql "SELECT account_id,username,role_id,account_type,COALESCE(student_id,''),COALESCE(teacher_id,''),COALESCE(administrator_id,''),enabled,SHA2(password_hash,256) FROM user_account ORDER BY account_id; SELECT role_id,role_name,account_type FROM role_info ORDER BY role_id; SELECT permission_id,permission_name FROM permission_info ORDER BY permission_id; SELECT role_id,permission_id FROM role_permission ORDER BY role_id,permission_id; SELECT COUNT(*) FROM student_info;"
}
function New-Secret {
    $Bytes = New-Object byte[] 24
    $Rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $Rng.GetBytes($Bytes); return [Convert]::ToBase64String($Bytes) }
    finally { [Array]::Clear($Bytes,0,$Bytes.Length); $Rng.Dispose() }
}
function New-WebSession { New-Object Microsoft.PowerShell.Commands.WebRequestSession }
function Get-Token($Page) {
    $Match = [regex]::Match([string]$Page.Content,'name="csrfToken"\s+value="([A-Za-z0-9_-]{43})"')
    if (-not $Match.Success) { throw 'Form security token was not found.' }
    return $Match.Groups[1].Value
}
function Read-Captcha($Session) {
    $ImageFile = Join-Path ([IO.Path]::GetTempPath()) ('sims-management-' + [guid]::NewGuid().ToString('N') + '.png')
    $script:ImageFiles.Add($ImageFile)
    Invoke-WebRequest -Uri "$BaseUrl/captcha" -WebSession $Session -UseBasicParsing -TimeoutSec 30 -OutFile $ImageFile
    Start-Process -FilePath $ImageFile
    $Code = Read-Host 'Enter the four characters in the verification image (not a password)'
    if ($Code -notmatch '^[A-Za-z0-9]{4}$') { throw 'Expected four alphanumeric characters.' }
    return $Code
}
function Get-Page($Session,[string]$Path) {
    Invoke-WebRequest -Uri "$BaseUrl$Path" -WebSession $Session -UseBasicParsing -TimeoutSec 30
}
function Form-Body($Fields) {
    $Pairs = foreach ($Key in $Fields.Keys) {
        foreach ($Item in @($Fields[$Key])) {
            [uri]::EscapeDataString([string]$Key) + '=' + [uri]::EscapeDataString([string]$Item)
        }
    }
    return ($Pairs -join '&')
}
function Post-Form($Session,[string]$Path,$Fields) {
    Invoke-WebRequest -Uri "$BaseUrl$Path" -Method Post -WebSession $Session -UseBasicParsing -TimeoutSec 30 -ContentType 'application/x-www-form-urlencoded' -Body (Form-Body $Fields)
}
function Test-Status($Session,[string]$Path,[string]$Method,$Fields,[int]$Expected) {
    try {
        if ($Method -eq 'Post') { $Result = Post-Form $Session $Path $Fields }
        else { $Result = Get-Page $Session $Path }
        return ([int]$Result.StatusCode -eq $Expected)
    } catch {
        if ($null -eq $_.Exception.Response) { throw 'HTTP status check could not connect.' }
        return ([int]$_.Exception.Response.StatusCode -eq $Expected)
    }
}
function Login([string]$Username,[string]$Secret) {
    $Session = New-WebSession
    $Page = Get-Page $Session '/login'
    Write-Host "Verification image for $Username"
    $Fields = @{username=$Username;password=$Secret;csrfToken=(Get-Token $Page);captcha=(Read-Captcha $Session)}
    try {
        $Dashboard = Post-Form $Session '/login' $Fields
        if ($Dashboard.Content -notmatch ('id="current-username">'+[regex]::Escape($Username)+'</dd>')) {
            throw 'Expected authenticated dashboard was not returned. Check the current verification image.'
        }
        return $Session
    } finally { $Fields.Clear() }
}
function Signed-Out($Session) { return ((Get-Page $Session '/dashboard').Content -match 'id="login-panel"') }
function Logout($Session) {
    $Page = Get-Page $Session '/dashboard'
    $Result = Post-Form $Session '/logout' @{csrfToken=(Get-Token $Page)}
    return ($Result.Content -match 'id="login-panel"')
}

try {
    if (-not (Test-Path -LiteralPath $Mysql -PathType Leaf)) { throw 'MySQL client not found.' }
    $Counts = Sql 'SELECT (SELECT COUNT(*) FROM user_account),(SELECT COUNT(*) FROM role_info),(SELECT COUNT(*) FROM permission_info),(SELECT COUNT(*) FROM role_permission),(SELECT COUNT(*) FROM user_account WHERE enabled=1);'
    Check 'Initial access-control state' ($Counts -eq "7`t3`t24`t28`t7")
    $Baseline = Snapshot
    $Collision = Sql "SELECT (SELECT COUNT(*) FROM student_info WHERE student_id='$Fixture')+(SELECT COUNT(*) FROM user_account WHERE username='$Fixture')+(SELECT COUNT(*) FROM role_info WHERE role_id='$Role');"
    if ($Collision -ne '0') { throw 'Fixture ID collision.' }
    $FixtureReserved = $true
    $AdminCredential = Import-Clixml -LiteralPath (Join-Path $Vault 'application-admin.xml')
    $TeacherCredential = Import-Clixml -LiteralPath (Join-Path $Vault 'application-T20240001.xml')
    if ($AdminCredential -isnot [pscredential] -or $AdminCredential.UserName -cne 'admin' -or $TeacherCredential -isnot [pscredential] -or $TeacherCredential.UserName -cne 'T20240001') { throw 'Invalid local credential.' }
    $AdminSecret = $AdminCredential.GetNetworkCredential().Password
    $TeacherSecret = $TeacherCredential.GetNetworkCredential().Password
    $InitialSecret = New-Secret; $ChangedSecret = New-Secret; $ResetSecret = New-Secret
    $Anonymous = New-WebSession
    Check 'Anonymous management redirect' ((Get-Page $Anonymous '/system/accounts').Content -match 'id="login-panel"')
    $AdminSession = Login 'admin' $AdminSecret
    $AccountsPage = Get-Page $AdminSession '/system/accounts'
    $RolesPage = Get-Page $AdminSession '/system/roles'
    Check 'Administrator account page' ($AccountsPage.Content -match 'id="account-management"')
    Check 'Administrator role page' ($RolesPage.Content -match 'id="role-management"')
    $AdminToken = Get-Token $AccountsPage
    $TeacherSession = Login 'T20240001' $TeacherSecret
    Check 'Teacher account access denied' (Test-Status $TeacherSession '/system/accounts' 'Get' $null 403)
    Check 'Teacher role access denied' (Test-Status $TeacherSession '/system/roles' 'Get' $null 403)
    $TeacherPage = Get-Page $TeacherSession '/account/password'
    Check 'Teacher personal password page' ($TeacherPage.Content -match 'id="change-password-form"')
    Check 'Teacher management mutation denied' (Test-Status $TeacherSession '/system/roles' 'Post' @{csrfToken=(Get-Token $TeacherPage);action='createRole';roleId=$Role;roleName='Unauthorized';accountType='STUDENT'} 403)
    Check 'Management CSRF rejection' (Test-Status $AdminSession '/system/roles' 'Post' @{action='createRole';roleId=$Role;roleName='Invalid';accountType='STUDENT'} 403)
    Check 'Cross-type permission rejected' (Test-Status $AdminSession '/system/roles' 'Post' @{csrfToken=$AdminToken;action='createRole';roleId=$Role;roleName='Invalid';accountType='STUDENT';permission='system.manage'} 400)
    $Result = Post-Form $AdminSession '/system/roles' @{csrfToken=$AdminToken;action='createRole';roleId=$Role;roleName='Temporary Student Role';accountType='STUDENT';permission=@('password.change.self','profile.read.self')}
    Check 'Role creation' ($Result.Content -match ('data-role-id="'+$Role+'"') -and (Sql "SELECT COUNT(*) FROM role_permission WHERE role_id='$Role';") -eq '2')
    Check 'Built-in administrator protection' (Test-Status $AdminSession '/system/roles' 'Post' @{csrfToken=$AdminToken;action='updateRole';roleId='ADMINISTRATOR';roleName='Invalid';permission='profile.read.self'} 400)
    $Inserted = Sql "INSERT INTO student_info(student_id,student_name,major_id,class_id,college_id,remark) SELECT '$Fixture','Temporary Test Student',major_id,class_id,college_id,'System management test fixture' FROM student_info WHERE student_id='S20240001'; SELECT ROW_COUNT();"
    if ($Inserted -ne '1') { throw 'Test profile insertion failed.' }
    Check 'Unassigned profile available' ((Get-Page $AdminSession '/system/accounts').Content -match ('STUDENT:'+$Fixture))
    $CreateFields = @{csrfToken=$AdminToken;action='createAccount';username=$Fixture;owner="STUDENT:$Fixture";roleId=$Role;newPassword=$InitialSecret;confirmPassword=$InitialSecret}
    try { $Result = Post-Form $AdminSession '/system/accounts' $CreateFields }
    finally { $CreateFields.Clear() }
    $AccountMatch = [regex]::Match([string]$Result.Content,('data-username="'+$Fixture+'"\s+data-account-id="([0-9]+)"'))
    Check 'Account creation' ($AccountMatch.Success)
    $AccountId = $AccountMatch.Groups[1].Value
    $Duplicate = @{csrfToken=$AdminToken;action='createAccount';username=$Fixture;owner="STUDENT:$Fixture";roleId=$Role;newPassword=$InitialSecret;confirmPassword=$InitialSecret}
    try { Check 'Duplicate account rejected' (Test-Status $AdminSession '/system/accounts' 'Post' $Duplicate 409) } finally { $Duplicate.Clear() }
    Check 'Role type mismatch rejected' (Test-Status $AdminSession '/system/accounts' 'Post' @{csrfToken=$AdminToken;action='updateAccount';accountId=$AccountId;username=$Fixture;roleId='TEACHER';enabled='1'} 400)
    Check 'Assigned role deletion rejected' (Test-Status $AdminSession '/system/roles' 'Post' @{csrfToken=$AdminToken;action='deleteRole';roleId=$Role} 409)
    $OwnAdminId = Sql "SELECT account_id FROM user_account WHERE username='admin';"
    Check 'Active administrator deletion rejected' (Test-Status $AdminSession '/system/accounts' 'Post' @{csrfToken=$AdminToken;action='deleteAccount';accountId=$OwnAdminId} 400)
    $StudentSession = Login $Fixture $InitialSecret
    Check 'Created account login' (-not (Signed-Out $StudentSession))
    Check 'Student administrative access denied' (Test-Status $StudentSession '/system/accounts' 'Get' $null 403)
    $Result = Post-Form $AdminSession '/system/roles' @{csrfToken=$AdminToken;action='updateRole';roleId=$Role;roleName='Updated Temporary Role';permission=@('password.change.self','student.read.self')}
    Check 'Role permissions updated' ($Result.Content -match 'Updated Temporary Role' -and (Sql "SELECT COUNT(*) FROM role_permission WHERE role_id='$Role' AND permission_id='student.read.self';") -eq '1')
    Check 'Permission change invalidates session' (Signed-Out $StudentSession)
    $StudentSession = Login $Fixture $InitialSecret
    $Result = Post-Form $AdminSession '/system/accounts' @{csrfToken=$AdminToken;action='updateAccount';accountId=$AccountId;username=$Fixture;roleId=$Role;enabled='0'}
    Check 'Account disabled' ((Sql "SELECT enabled FROM user_account WHERE account_id=$AccountId;") -eq '0')
    Check 'Disabled account session invalidated' (Signed-Out $StudentSession)
    $Result = Post-Form $AdminSession '/system/accounts' @{csrfToken=$AdminToken;action='updateAccount';accountId=$AccountId;username=$Fixture;roleId='STUDENT';enabled='1'}
    Check 'Account reenabled and role reassigned' ((Sql "SELECT role_id,enabled FROM user_account WHERE account_id=$AccountId;") -eq "STUDENT`t1")
    $StudentSession = Login $Fixture $InitialSecret
    $StudentToken = Get-Token (Get-Page $StudentSession '/account/password')
    $ChangeFields = @{csrfToken=$StudentToken;action='changePassword';currentPassword=$ResetSecret;newPassword=$ChangedSecret;confirmPassword=$ChangedSecret}
    try {
        Check 'Incorrect current password rejected' (Test-Status $StudentSession '/account/password' 'Post' $ChangeFields 400)
        $ChangeFields.currentPassword = $InitialSecret
        $ChangeFields.confirmPassword = $ResetSecret
        Check 'Password confirmation mismatch rejected' (Test-Status $StudentSession '/account/password' 'Post' $ChangeFields 400)
        $ChangeFields.confirmPassword = $ChangedSecret
        $Result = Post-Form $StudentSession '/account/password' $ChangeFields
        Check 'Personal password change signs out' ($Result.Content -match 'id="login-panel"' -and (Signed-Out $StudentSession))
    } finally { $ChangeFields.Clear() }
    $StudentSession = Login $Fixture $ChangedSecret
    Check 'Changed password login' (-not (Signed-Out $StudentSession))
    $ResetFields = @{csrfToken=$AdminToken;action='resetPassword';accountId=$AccountId;currentPassword=$InitialSecret;newPassword=$ResetSecret;confirmPassword=$ResetSecret}
    try {
        Check 'Administrator reset requires current password' (Test-Status $AdminSession '/system/accounts' 'Post' $ResetFields 400)
        $ResetFields.currentPassword = $AdminSecret
        $Result = Post-Form $AdminSession '/system/accounts' $ResetFields
        Check 'Administrator password reset' ($Result.Content -match 'id="management-success"')
    } finally { $ResetFields.Clear() }
    Check 'Password reset invalidates existing session' (Signed-Out $StudentSession)
    $StudentSession = Login $Fixture $ResetSecret
    Check 'Reset password login' (-not (Signed-Out $StudentSession))
    $Result = Post-Form $AdminSession '/system/accounts' @{csrfToken=$AdminToken;action='deleteAccount';accountId=$AccountId}
    Check 'Account deletion preserves profile' ((Sql "SELECT (SELECT COUNT(*) FROM user_account WHERE account_id=$AccountId),(SELECT COUNT(*) FROM student_info WHERE student_id='$Fixture');") -eq "0`t1")
    Check 'Deleted account session invalidated' (Signed-Out $StudentSession)
    $Result = Post-Form $AdminSession '/system/roles' @{csrfToken=$AdminToken;action='deleteRole';roleId=$Role}
    Check 'Unused custom role deleted' ((Sql "SELECT COUNT(*) FROM role_info WHERE role_id='$Role';") -eq '0')
    Check 'Teacher logout' (Logout $TeacherSession)
    Check 'Administrator logout' (Logout $AdminSession)
} catch {
    $Failed = $true
    Write-Host "Error Type: $($_.Exception.GetType().FullName)"
    Write-Host "Script Line: $($_.InvocationInfo.ScriptLineNumber)"
    Write-Host 'Test execution stopped. Cleanup will still run.'
} finally {
    if ($FixtureReserved) {
        try {
            $null = Sql "START TRANSACTION; DELETE FROM user_account WHERE student_id='$Fixture'; DELETE FROM role_permission WHERE role_id='$Role'; DELETE FROM role_info WHERE role_id='$Role'; DELETE FROM student_info WHERE student_id='$Fixture'; COMMIT;"
            Check 'Original account and permission data preserved' ((Snapshot) -ceq $Baseline)
            Write-Host 'Temporary test data cleared.'
        } catch { $Failed = $true; Write-Host "[ERROR] Cleanup verification failed. Fixture ID: $Fixture; Role ID: $Role" }
    }
    if ($AdminCredential -is [pscredential]) { $AdminCredential.Password.Dispose() }
    if ($TeacherCredential -is [pscredential]) { $TeacherCredential.Password.Dispose() }
    $AdminSecret=$null; $TeacherSecret=$null; $InitialSecret=$null; $ChangedSecret=$null; $ResetSecret=$null; $Baseline=$null
    foreach ($ImageFile in $script:ImageFiles) { Remove-Item -LiteralPath $ImageFile -Force -ErrorAction SilentlyContinue }
    Write-Host 'Temporary credentials cleared.'
}
Write-Host "Total Tests: $script:Total"
Write-Host "Passed: $script:Passed"
Write-Host "Failed: $($script:Total-$script:Passed)"
if ($Failed -or $script:Total -ne 39 -or $script:Passed -ne 39) { Write-Host 'OVERALL RESULT: FAIL'; exit 1 }
Write-Host 'OVERALL RESULT: PASS'

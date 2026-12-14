param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('admin','T20240001','T20240002','S20240001','S20240002','S20240003','S20240004')]
    [string]$Username
)
$ErrorActionPreference = 'Stop'
$Credential = $null
try {
    $Vault = Join-Path $env:LOCALAPPDATA 'SIMS\Credentials'
    $Credential = Import-Clixml -LiteralPath (Join-Path $Vault "application-$Username.xml")
    if ($Credential -isnot [pscredential] -or $Credential.UserName -cne $Username -or $Credential.Password.Length -eq 0) {
        throw 'Invalid local application credential.'
    }
    Set-Clipboard -Value $Credential.GetNetworkCredential().Password
    Write-Host 'Application password copied to clipboard. Clear the clipboard after use.'
} finally {
    if ($Credential -is [pscredential]) { $Credential.Password.Dispose() }
}

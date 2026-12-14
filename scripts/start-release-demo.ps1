[CmdletBinding()]
param([switch]$Https)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$App = 'student-information-management-system'
$Port = if ($Https) { 8443 } else { 8080 }
$TomcatHome = $env:CATALINA_HOME
if (-not $TomcatHome) { $TomcatHome = [Environment]::GetEnvironmentVariable('CATALINA_HOME','User') }
if (-not $TomcatHome) { throw 'CATALINA_HOME is not configured.' }
$Jdk = $env:JAVA_HOME
if (-not $Jdk) { throw 'JAVA_HOME is not configured.' }
$War = Join-Path $Root "target/$App.war"
foreach ($File in @($War,(Join-Path $TomcatHome 'bin\catalina.bat'),(Join-Path $Jdk 'bin\keytool.exe'))) {
    if (-not (Test-Path -LiteralPath $File -PathType Leaf)) { throw "Missing prerequisite: $File" }
}
if (Get-NetTCPConnection -LocalPort 8080,8443,18080 -State Listen -ErrorAction SilentlyContinue) { throw 'Stop existing application and test servers.' }
if (Test-Path Env:SIMS_INTEGRATION_CHALLENGE) { throw 'Test-only challenge environment is present.' }
if (Test-Path Env:SIMS_DB_PASSWORD) { throw 'Use a clean terminal without runtime database credentials.' }
$Base = Join-Path $env:LOCALAPPDATA ('SIMS\ReleaseRuntime\demo-' + [guid]::NewGuid().ToString('N'))
$SavedBase = $env:CATALINA_BASE
$SavedHome = $env:CATALINA_HOME
$Credential = $null
$Created = $false
try {
    $null = New-Item -ItemType Directory -Path $Base -Force
    $Created = $true
    foreach ($Name in @('conf','logs','temp','work','webapps')) { $null = New-Item -ItemType Directory -Path (Join-Path $Base $Name) }
    foreach ($Name in @('web.xml','catalina.properties','logging.properties')) { Copy-Item -LiteralPath (Join-Path $TomcatHome "conf\$Name") -Destination (Join-Path $Base "conf\$Name") }
    '<Context />' | Set-Content -LiteralPath (Join-Path $Base 'conf\context.xml') -Encoding ASCII
    $Connector = '<Connector address="127.0.0.1" port="8080" protocol="org.apache.coyote.http11.Http11NioProtocol" connectionTimeout="20000" serverRemoveAppProvidedValues="true" />'
    if ($Https) {
        $Keytool = Join-Path $Jdk 'bin\keytool.exe'
        $Bytes = New-Object byte[] 24
        $Rng = [Security.Cryptography.RandomNumberGenerator]::Create()
        try { $Rng.GetBytes($Bytes); $env:SIMS_RELEASE_TLS_PASSWORD = [Convert]::ToBase64String($Bytes) } finally { [Array]::Clear($Bytes,0,$Bytes.Length); $Rng.Dispose() }
        $Store = Join-Path $Base 'conf\demo.p12'
        $Certificate = Join-Path $Base 'localhost.cer'
        & $Keytool -genkeypair -alias sims-demo -keyalg RSA -keysize 2048 -validity 7 -dname 'CN=localhost' -ext 'SAN=dns:localhost,ip:127.0.0.1' -storetype PKCS12 -keystore $Store -storepass:env SIMS_RELEASE_TLS_PASSWORD -keypass:env SIMS_RELEASE_TLS_PASSWORD
        if ($LASTEXITCODE -ne 0) { throw 'Local TLS key generation failed.' }
        & $Keytool -exportcert -alias sims-demo -keystore $Store -storepass:env SIMS_RELEASE_TLS_PASSWORD -file $Certificate
        if ($LASTEXITCODE -ne 0) { throw 'Local certificate export failed.' }
        Add-Content -LiteralPath (Join-Path $Base 'conf\catalina.properties') -Value "`r`norg.apache.tomcat.util.digester.PROPERTY_SOURCE=org.apache.tomcat.util.digester.EnvironmentPropertySource" -Encoding ASCII
        $Connector = @'
<Connector address="127.0.0.1" port="8443" protocol="org.apache.coyote.http11.Http11NioProtocol" SSLEnabled="true" scheme="https" secure="true" serverRemoveAppProvidedValues="true">
  <SSLHostConfig protocols="TLSv1.2,TLSv1.3">
    <Certificate certificateKeystoreFile="conf/demo.p12" certificateKeystoreType="PKCS12" certificateKeystorePassword="${SIMS_RELEASE_TLS_PASSWORD}" certificateKeyAlias="sims-demo" type="RSA" />
  </SSLHostConfig>
</Connector>
'@
    }
    $Config = @"
<?xml version="1.0" encoding="UTF-8"?>
<Server port="-1" shutdown="SHUTDOWN">
  <Listener className="org.apache.catalina.startup.VersionLoggerListener" />
  <Listener className="org.apache.catalina.core.JreMemoryLeakPreventionListener" />
  <Service name="Catalina">
    $Connector
    <Engine name="Catalina" defaultHost="localhost">
      <Host name="localhost" appBase="webapps" unpackWARs="true" autoDeploy="false" deployOnStartup="true" />
    </Engine>
  </Service>
</Server>
"@
    [xml]$Parsed = $Config
    $Parsed.Save((Join-Path $Base 'conf\server.xml'))
    Copy-Item -LiteralPath $War -Destination (Join-Path $Base "webapps\$App.war")
    if ((Get-FileHash -LiteralPath $War).Hash -ne (Get-FileHash -LiteralPath (Join-Path $Base "webapps\$App.war")).Hash) { throw 'WAR copy mismatch.' }
    $Credential = Import-Clixml -LiteralPath (Join-Path $env:LOCALAPPDATA 'SIMS\Credentials\database-sims_app.xml')
    if ($Credential -isnot [pscredential] -or $Credential.UserName -cne 'sims_app' -or $Credential.Password.Length -eq 0) { throw 'Invalid local DB credential.' }
    $env:SIMS_DB_PASSWORD = $Credential.GetNetworkCredential().Password
    $env:CATALINA_HOME = $TomcatHome
    $env:CATALINA_BASE = $Base
    Write-Host '[PASS] Dedicated application-only loopback configuration created.'
    Write-Host "Runtime directory: $Base"
    Write-Host "Port: $Port"
    if ($Https) { Write-Host "Local public certificate: $Certificate"; Write-Host 'Use ReleaseHttpCheck to verify TLS without changing global trust.' }
    & (Join-Path $TomcatHome 'bin\catalina.bat') run
    if ($LASTEXITCODE -ne 0) { throw 'Tomcat exited with an error.' }
} finally {
    Remove-Item Env:SIMS_DB_PASSWORD, Env:SIMS_RELEASE_TLS_PASSWORD -ErrorAction SilentlyContinue
    if ($Credential -is [pscredential]) { $Credential.Password.Dispose() }
    if ($null -eq $SavedBase) { Remove-Item Env:CATALINA_BASE -ErrorAction SilentlyContinue } else { $env:CATALINA_BASE = $SavedBase }
    if ($null -eq $SavedHome) { Remove-Item Env:CATALINA_HOME -ErrorAction SilentlyContinue } else { $env:CATALINA_HOME = $SavedHome }
    if ($Created) {
        if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) { Write-Warning 'Port still listening; runtime retained. Stop the owned process before cleanup.' }
        else { Remove-Item -LiteralPath $Base -Recurse -Force; Write-Host '[PASS] Temporary runtime removed.' }
    }
}

# Optional Windows release packaging. A valid publisher identity is required.
[CmdletBinding(DefaultParameterSetName='Certificate')]
param(
    [Parameter(Mandatory)][string]$App,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [Parameter(Mandatory)][uri]$TimestampServer,
    [Parameter(Mandatory,ParameterSetName='Certificate')][ValidatePattern('^[0-9A-Fa-f]{40}$')][string]$Thumbprint,
    [Parameter(Mandatory,ParameterSetName='Service')][string]$SigningDlib,
    [Parameter(Mandatory,ParameterSetName='Service')][string]$Metadata
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if ($env:OS -ne 'Windows_NT') { throw 'Run this command on a Windows signing host.' }
if ($TimestampServer.Scheme -notin @('http','https')) { throw 'An RFC 3161 timestamp URL is required.' }
$tool=(Get-Command signtool.exe -CommandType Application).Source
$nsis=(Get-Command makensis.exe -CommandType Application).Source
if ($PSCmdlet.ParameterSetName -eq 'Service') {
    $identity=@('/dlib',(Resolve-Path -LiteralPath $SigningDlib).Path,'/dmdf',(Resolve-Path -LiteralPath $Metadata).Path)
} else {
    $identity=@('/sha1',$Thumbprint)
}
function Add-VerifiedSignature([string]$File) {
    & $tool sign /fd SHA256 /tr $TimestampServer.AbsoluteUri /td SHA256 @identity $File
    if ($LASTEXITCODE -ne 0) { throw 'Signing or timestamp failed.' }
    & $tool verify /pa /all /tw $File
    if ($LASTEXITCODE -ne 0) { throw 'Authenticode validation failed.' }
    $signature=Get-AuthenticodeSignature -FilePath $File
    if ($signature.Status -ne 'Valid' -or !$signature.TimeStamperCertificate) { throw 'Expected a trusted timestamped signature.' }
}
$source=(Resolve-Path -LiteralPath $App).Path
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Choose a new output directory to protect previous releases.' }
$dir=(New-Item -ItemType Directory -Path $OutputDirectory).FullName
$exe=Join-Path $dir 'LovelyClipboard.exe'
$setup=Join-Path $dir 'LovelyClipboard-Setup.exe'
Copy-Item -LiteralPath $source -Destination $exe
Add-VerifiedSignature $exe
& $nsis "/DDIST=$dir" (Join-Path $PSScriptRoot 'setup.nsi')
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $setup)) { throw 'Installer packaging failed.' }
Add-VerifiedSignature $setup
$manifest=foreach ($file in @($exe,$setup)) {
    (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()+'  '+(Split-Path -Leaf $file)
}
[IO.File]::WriteAllText((Join-Path $dir 'Windows-SHA256SUMS.txt'),($manifest -join "`n")+"`n",[Text.Encoding]::ASCII)

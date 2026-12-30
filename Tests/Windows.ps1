# Run only on a fresh hosted Windows VM. Replaces its clipboard with synthetic test data.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or $env:RUNNER_OS -ne 'Windows') {
    throw 'Requires an isolated GitHub-hosted Windows runner.'
}
$release = 'https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.1'
$base = Join-Path $env:RUNNER_TEMP 'Clip release check'
$installed = Join-Path $env:LOCALAPPDATA 'Programs\LovelyClipboard\LovelyClipboard.exe'
$history = Join-Path $env:LOCALAPPDATA 'LovelyClipboard'
$registration = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'LovelyClipboard.lnk'
function Read-Startup {
    (Get-ItemProperty -Path $registration -Name LovelyClipboard -ErrorAction SilentlyContinue | Select-Object -ExpandProperty LovelyClipboard)
}
function Confirm-Eventually([scriptblock]$Test, [string]$What) {
    for ($n=0; $n -lt 80; $n++) {
        if (& $Test) { Write-Host "PASS $What"; return }
        Start-Sleep -Milliseconds 200
    }
    throw "Timeout while checking $What"
}
function Invoke-Checked([string]$Program, [string]$Option) {
    $p = Start-Process -FilePath $Program -ArgumentList $Option -PassThru
    if (-not $p.WaitForExit(45000)) { $p.Kill(); throw "Timeout running $Option" }
    if ($p.ExitCode -ne 0) { throw "Failed $Option with exit code $($p.ExitCode)" }
    Write-Host "PASS $(Split-Path -Leaf $Program) $Option"
}
if ((Test-Path $installed) -or (Test-Path $history) -or (Read-Startup)) { throw 'Expected a clean VM.' }
New-Item $base -ItemType Directory | Out-Null
$ProgressPreference = 'SilentlyContinue'
$hashes = @{}
foreach ($line in Get-Content (Join-Path $PSScriptRoot '..\Signatures\Windows-SHA256SUMS.txt')) {
    if ($line -notmatch '^([0-9a-f]{64})  (LovelyClipboard(?:-Setup)?\.exe)$') { throw 'Invalid release manifest' }
    $name=$Matches[2]
    $hashes[$name]=$Matches[1]
    $file=Join-Path $base $name
    Invoke-WebRequest -UseBasicParsing -Uri "$release/$name" -OutFile $file
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $file).Hash -ne $hashes[$name]) { throw "Wrong SHA256 for $name" }
    Write-Host "PASS published SHA256 $name"
}
$portable = Join-Path $base 'LovelyClipboard.exe'
$setup = Join-Path $base 'LovelyClipboard-Setup.exe'
Invoke-Checked $portable '--test'
Invoke-Checked $setup '/S'
if ((Get-FileHash $installed).Hash -ne $hashes['LovelyClipboard.exe']) { throw 'Installed bytes differ' }
if (-not (Test-Path $shortcut)) { throw 'Missing Start Menu shortcut' }
$expected = '"' + $installed + '" --login'
if ((Read-Startup) -ne $expected) { throw 'Unexpected login entry' }
Write-Host 'PASS startup path, Start Menu shortcut and installed EXE'
Invoke-Checked $installed '--smoke'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class ClipTest {
    [DllImport("user32.dll")] public static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, uint message, UIntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr parent, int id);
    [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr window, uint message, IntPtr w, IntPtr l);
}
'@
function Send-MenuChoice([int]$Choice) {
    if (![ClipTest]::PostMessage($app.MainWindowHandle, 0x8001, [UIntPtr][uint32]$Choice, [IntPtr]::Zero)) { throw 'Menu command failed' }
}
$app = Start-Process $installed -PassThru
try {
    Confirm-Eventually { $app.Refresh(); $app.MainWindowHandle -ne 0 -and (Test-Path "$history\options") } 'normal first launch'
    $list = [ClipTest]::GetDlgItem($app.MainWindowHandle, 12)
    if ($list -eq [IntPtr]::Zero) { throw 'No history list' }
    $first = 'LovelyClipboard synthetic text A'
    $second = 'LovelyClipboard synthetic text B'
    Set-Clipboard -Value $first
    Confirm-Eventually { [ClipTest]::SendMessage($list,0x18b,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -eq 1 } 'capture A'
    Set-Clipboard -Value $second
    Confirm-Eventually { [ClipTest]::SendMessage($list,0x18b,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -eq 2 } 'capture B'
    Send-MenuChoice 20
    Confirm-Eventually { -not (Read-Startup) } 'disable launch at login'
    Send-MenuChoice 20
    Confirm-Eventually { (Read-Startup) -eq $expected } 're-enable launch at login'
    Send-MenuChoice 21
    Confirm-Eventually { (Get-Content "$history\options" -Raw) -match 'quiet' } 'disable flashes'
    Send-MenuChoice 21
    Confirm-Eventually { (Get-Content "$history\options" -Raw) -match 'flash' } 're-enable flashes'
    [void][ClipTest]::SendMessage($list,0x186,[IntPtr]1,[IntPtr]::Zero)
    # Don't take a competing clipboard lock while the application is writing.
    $before = [ClipTest]::GetClipboardSequenceNumber()
    Send-MenuChoice 2
    Confirm-Eventually { [ClipTest]::GetClipboardSequenceNumber() -ne $before } 'restore changed the clipboard'
    Confirm-Eventually {
        try { ([string](Get-Clipboard -Raw)).TrimEnd() -ceq $first }
        catch [System.Runtime.InteropServices.ExternalException] { $false }
    } 'restore A through the Windows clipboard'
} finally {
    if (!$app.HasExited) {
        [void]$app.CloseMainWindow()
        if (!$app.WaitForExit(3000)) { $app.Kill(); $app.WaitForExit() }
    }
}
$login = Start-Process $installed -ArgumentList '--login' -PassThru
Start-Sleep -Seconds 2
if ($login.HasExited) { throw 'Login invocation exited early' }
$login.Kill()
$login.WaitForExit()
Write-Host 'PASS launch with --login (no actual reboot)'
$uninstall = Join-Path (Split-Path $installed) 'Uninstall.exe'
Invoke-Checked $uninstall '/S'
Confirm-Eventually { !(Test-Path $installed) -and !(Test-Path $shortcut) -and !(Read-Startup) } 'uninstall removes program, shortcut and startup entry'
if (!(Test-Path "$history\history")) { throw 'History unexpectedly removed' }
Write-Host 'PASS history retained after removal'

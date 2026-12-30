# Run only on a fresh hosted Windows VM. Replaces its clipboard with synthetic test data.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or $env:RUNNER_OS -ne 'Windows') {
    throw 'Requires an isolated GitHub-hosted Windows runner.'
}
$release = 'https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.4'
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
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, [Out] int[] bounds);
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, int flags, int extra);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool AllowSetForegroundWindow(uint pid);
    [DllImport("user32.dll")] public static extern IntPtr GetWindowLongPtrW(IntPtr hwnd, int index);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hwnd, [Out] int[] bounds);
    [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr hwnd, IntPtr dc);
    [DllImport("gdi32.dll")] public static extern bool BitBlt(IntPtr dst,int x,int y,int w,int h,IntPtr src,int sx,int sy,int op);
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
$login.Refresh()
Write-Host "Hidden login, working set $($login.WorkingSet64) private bytes $($login.PrivateMemorySize64)"
$login.Kill()
$login.WaitForExit()
Write-Host 'PASS launch with --login (no actual reboot)'
$uninstall = Join-Path (Split-Path $installed) 'Uninstall.exe'
Invoke-Checked $uninstall '/S'
Confirm-Eventually { !(Test-Path $installed) -and !(Test-Path $shortcut) -and !(Read-Startup) } 'uninstall removes program, shortcut and startup entry'
if (!(Test-Path "$history\history")) { throw 'History unexpectedly removed' }
Write-Host 'PASS history retained after removal'

# Reinstall like an ordinary user. Test only synthetic, paused history on a hosted VM.
$utf8 = New-Object System.Text.UTF8Encoding($false)
$items = @(
  'LovelyClipboard', 'Return a selected item to the active app', 'Palette   #3F83EE',
  (-join ([char[]](0x5e9,0x5dc,0x5d5,0x5dd,32,0x5e2,0x5d5,0x5dc,0x5dd))),
  'Lunch at 12:30?', 'https://maccy.app/', 'Notes from the workshop - 1. Collect feedback 2. Share the draft',
  'Ctrl+Shift+C', 'rgba(33, 102, 221, 0.95)', 'San Francisco, CA', 'Boarding passes.pdf'
)
$records = @('LC1 12')
for ($i=0; $i -lt $items.Length; $i++) {
    $value = $items[$i]
    $id = $i+1
    [IO.File]::WriteAllText("$history\$id.clip", $value, $utf8)
    $records += "$id $([int]($i -lt 2)) 1 $($utf8.GetByteCount($value)) $value"
}
[IO.File]::WriteAllText("$history\history", ($records -join "`n")+"`n", $utf8)
[IO.File]::WriteAllText("$history\options", "manual flash paused`n", $utf8)
# Opening under a stationary cursor should preserve keyboard selection.
Add-Type -AssemblyName System.Windows.Forms
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
[System.Windows.Forms.Cursor]::Position = [Drawing.Point]::new([int]($area.Width/2),[int]($area.Height/2))
Write-Host "Initial pointer $([System.Windows.Forms.Cursor]::Position)"
$normal = Start-Process $setup -PassThru
if (!$normal.WaitForExit(30000) -or $normal.ExitCode -ne 0) { throw 'Normal installation failed' }
Confirm-Eventually { (Get-Process LovelyClipboard -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -ne 0) } 'setup opened history without a second click'
if (Read-Startup) { throw 'Setup lost the previous login opt-out' }
$app = Get-Process LovelyClipboard | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
$hwnd = $app.MainWindowHandle
$list = [ClipTest]::GetDlgItem($hwnd,12)
Confirm-Eventually { [ClipTest]::SendMessage($list,0x18b,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -eq 11 } 'fixture loaded'
$initial = [ClipTest]::SendMessage($list,0x188,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32()
Write-Host "Initial selected row $initial"
Start-Sleep -Milliseconds 400
Add-Type -AssemblyName System.Drawing
$bounds = New-Object int[] 4
if (![ClipTest]::GetClientRect($hwnd, $bounds)) { throw 'Could not inspect panel dimensions' }
Write-Host "Panel size $($bounds[2]) x $($bounds[3]) px"
$bmp = New-Object Drawing.Bitmap($bounds[2], $bounds[3])
$g = [Drawing.Graphics]::FromImage($bmp)
$target = $g.GetHdc()
$source = [ClipTest]::GetDC($hwnd)
$ok = [ClipTest]::BitBlt($target,0,0,$bounds[2],$bounds[3],$source,0,0,0x00cc0020)
[void][ClipTest]::ReleaseDC($hwnd,$source)
$g.ReleaseHdc($target)
$g.Dispose()
if (!$ok) { throw 'Unable to capture synthetic picker' }
$bmp.Save((Join-Path $env:RUNNER_TEMP 'picker.png'), [Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
if ($initial -ne 2) { throw "Expected first unpinned selection, found $initial" }
$app.Refresh()
Write-Host "Picker with 11 synthetic rows, working set $($app.WorkingSet64) private bytes $($app.PrivateMemorySize64)"
$rect = New-Object int[] 4
if (![ClipTest]::GetWindowRect($list, $rect)) { throw 'Could not inspect list position' }
[System.Windows.Forms.Cursor]::Position = [Drawing.Point]::new($rect[0]+30,$rect[1]+10)
Confirm-Eventually { [ClipTest]::SendMessage($list,0x188,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -eq 0 } 'moving the pointer selects a row'
[System.Windows.Forms.Cursor]::Position = [Drawing.Point]::new(20,20)
$search = [ClipTest]::GetDlgItem($hwnd,11)
# Deliver characters to the real edit control, whose owner is another process.
foreach ($ch in 'Palette'.ToCharArray()) {
    if (![ClipTest]::PostMessage($search,0x102,[UIntPtr][uint32]$ch,[IntPtr]1)) { throw 'Keyboard input failed' }
}
Confirm-Eventually { [ClipTest]::SendMessage($search,0x0e,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -eq 7 } 'edit accepted all seven characters'
Confirm-Eventually { [ClipTest]::SendMessage($list,0x18b,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -eq 1 } 'incremental search'
[void][ClipTest]::SendMessage([ClipTest]::GetDlgItem($hwnd,23),0xf5,[IntPtr]::Zero,[IntPtr]::Zero)
Confirm-Eventually { [ClipTest]::SendMessage($list,0x18b,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -eq 11 } 'clear search'
# The receiver belongs to this test and lives only on the disposable VM.
# Pump its message loop during foreground changes and SendInput delivery.
function Wait-UI([scriptblock]$Check, [string]$Name) {
    for ($j=0; $j -lt 200; $j++) {
        [System.Windows.Forms.Application]::DoEvents()
        if (& $Check) { Write-Host "PASS $Name"; return }
        Start-Sleep -Milliseconds 40
    }
    Write-Host "Picker visible=$([ClipTest]::IsWindowVisible($hwnd)), foreground=$([ClipTest]::GetForegroundWindow()), panel=$hwnd, receiver=$($receiver.Handle), focused=$($edit.Focused), length=$($edit.TextLength)"
    if ($Name -like 'Enter pasted*' -and $edit.Focused -and [ClipTest]::GetForegroundWindow() -eq $receiver.Handle) {
        Write-Host "Clipboard contains expected result $(([string](Get-Clipboard -Raw)).TrimEnd() -ceq $items[2])"
        [ClipTest]::keybd_event(17,0,0,0)
        [ClipTest]::keybd_event(86,0,0,0)
        [ClipTest]::keybd_event(86,0,2,0)
        [ClipTest]::keybd_event(17,0,2,0)
        Start-Sleep -Milliseconds 100
        [System.Windows.Forms.Application]::DoEvents()
        Write-Host "Keyboard control experiment length=$($edit.TextLength)"
        $edit.Clear()
        [void][ClipTest]::SendMessage($edit.Handle,0x302,[IntPtr]::Zero,[IntPtr]::Zero)
        Write-Host "WM_PASTE control experiment length=$($edit.TextLength)"
    }
    throw "Timeout checking $Name"
}
function Open-Picker {
    [void][ClipTest]::AllowSetForegroundWindow([uint32]$app.Id)
    if (![ClipTest]::PostMessage($hwnd,0x312,[UIntPtr][uint32]1,[IntPtr]0x430007)) { throw 'Hotkey dispatch failed' }
    Wait-UI { [ClipTest]::IsWindowVisible($hwnd) -and [ClipTest]::GetForegroundWindow() -eq $hwnd } 'hotkey message opened the floating panel'
    if ([ClipTest]::SendMessage($list,0x188,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -ne 2) { throw 'Lost first unpinned selection on reopen' }
}
$style = [ClipTest]::GetWindowLongPtrW($hwnd,-20).ToInt64()
if (($style -band 0x88) -ne 0x88) { throw 'Expected topmost tool window' }
Write-Host 'PASS floating window style'
$receiver = New-Object System.Windows.Forms.Form
$receiver.Text = 'Synthetic paste receiver'
$edit = New-Object System.Windows.Forms.TextBox
$receiver.Controls.Add($edit)
$edit.Add_KeyDown({ Write-Host "Test field received key code $($_.KeyCode) modifiers $($_.Modifiers)" })
$other = New-Object System.Windows.Forms.TextBox
$other.Top = 45
$receiver.Controls.Add($other)
$script:changeField = $false
$receiver.Add_Activated({ if ($script:changeField) { [void]$other.Focus() } })
try {
    $receiver.Show()
    $receiver.Activate()
    [void]$edit.Focus()
    [void][ClipTest]::SetForegroundWindow($receiver.Handle)
    Wait-UI { $edit.Focused -and [ClipTest]::GetForegroundWindow() -eq $receiver.Handle -and ![ClipTest]::IsWindowVisible($hwnd) } 'outside activation dismissed the panel'
    Wait-UI { [ClipTest]::SendMessage($list,0x18b,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32() -eq 0 } 'released the hidden list'
    Write-Host "Synthetic receiver $($edit.Handle) class=$($edit.GetType().Name)"
    Open-Picker
    [void][ClipTest]::PostMessage($search,0x100,[UIntPtr][uint32]13,[IntPtr]1)
    Wait-UI { $edit.Text -ceq $items[2] -and $edit.Focused -and ![ClipTest]::IsWindowVisible($hwnd) } 'Enter pasted into the exact original text field'
    $edit.Clear()
    Open-Picker
    # Switch to a different field during activation of the same top-level
    # window. The application must reject this destination.
    $script:changeField = $true
    [void][ClipTest]::PostMessage($search,0x100,[UIntPtr][uint32]13,[IntPtr]1)
    Wait-UI { $other.Focused -and ![ClipTest]::IsWindowVisible($hwnd) } 'receiving application moved focus to another field'
    Start-Sleep -Milliseconds 700
    [System.Windows.Forms.Application]::DoEvents()
    if ($edit.TextLength -ne 0 -or $other.TextLength -ne 0) { throw 'Unexpected paste after field change' }
    Write-Host 'PASS no paste when the focused field changed'
    $script:changeField = $false
    [void]$edit.Focus()
    Open-Picker
    [void][ClipTest]::PostMessage($hwnd,0x8001,[UIntPtr][uint32]27,[IntPtr]::Zero)
    Wait-UI { (Get-Content "$history\options" -Raw) -match 'copy-only' } 'disable automatic paste'
    # Single left click on the first pin, no double click or Enter.
    [void][ClipTest]::PostMessage($list,0x201,[UIntPtr][uint32]1,[IntPtr]0x0a001e)
    [void][ClipTest]::PostMessage($list,0x202,[UIntPtr]::Zero,[IntPtr]0x0a001e)
    Wait-UI { ![ClipTest]::IsWindowVisible($hwnd) -and $edit.Focused } 'copy-only returned focus'
    Start-Sleep -Milliseconds 650
    [System.Windows.Forms.Application]::DoEvents()
    if ($edit.TextLength -ne 0 -or ([string](Get-Clipboard -Raw)).TrimEnd() -cne $items[0]) { throw 'Expected copy without paste' }
    Write-Host 'PASS copy-only left the receiver untouched'
    Open-Picker
    [void][ClipTest]::PostMessage($search,0x100,[UIntPtr][uint32]27,[IntPtr]1)
    Wait-UI { ![ClipTest]::IsWindowVisible($hwnd) -and $edit.Focused } 'Escape restored the previous field'
    Open-Picker
} finally {
    $receiver.Dispose()
}
[void][ClipTest]::SendMessage([ClipTest]::GetDlgItem($hwnd,9),0xf5,[IntPtr]::Zero,[IntPtr]::Zero)
if (!$app.WaitForExit(5000)) { throw 'Power action did not quit' }
Write-Host 'PASS native panel controls'

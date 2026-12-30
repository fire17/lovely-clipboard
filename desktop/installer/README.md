# Windows packaging

For normal use, download [LovelyClipboard-Setup.exe](https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.5/LovelyClipboard-Setup.exe). It bundles the same [portable app](https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.5/LovelyClipboard.exe), including the compiled Love runtime. No SDK, separate DLL download, PowerShell or administrator account is required for ordinary use. The target is Windows 10 or 11 x64.

Setup validates the app with a small in-memory test, installs to `%LOCALAPPDATA%\Programs\LovelyClipboard`, creates a Start Menu shortcut and opens the app. Quit any previous copy first. Recording and login start enabled on a fresh installation. Setup preserves an existing opt-out. Uninstall through Windows Settings → Apps. Removal keeps history in `%LOCALAPPDATA%\LovelyClipboard`.

The app and installer lack Microsoft Authenticode signatures. Windows may show an unknown publisher warning. Check the [pinned hashes](../../Signatures/Windows-SHA256SUMS.txt) before running and follow your organization's software policy. Do not switch off Windows security controls.

## Building the installer

These steps are for maintainers. Using NSIS 3.13, run from the source root with the compiled app in a separate directory.

```sh
makensis "-DDIST=/absolute/path/to/release" desktop/installer/setup.nsi
```

On Windows use `makensis.exe` with `/DDIST=C:\path\to\release`. Use `/S` for a silent test installation that skips the immediate launch. Run the [Windows release check](../../.github/workflows/windows.yml) on a fresh hosted runner. It checks the published bytes, install path, startup, settings, clipboard round trip and removal using synthetic data. It cannot judge the visual appearance of the tray or simulate physical sign-in.

## Optional Authenticode release

The previews are unsigned on Windows. The [signing helper](sign.ps1) is for a Windows release host with a trusted publisher identity, the Windows SDK SignTool and NSIS on PATH. It works on a copy, signs the application first, packages that signed application, signs the installer, checks both signatures and timestamps, then generates fresh checksums. It does not upload anything.

Choose either a code-signing certificate accessible through the current user's Windows certificate store or the Microsoft Artifact Signing client with an authorized profile. Supply your provider's RFC 3161 timestamp endpoint. Keep keys, credentials and service metadata outside the checkout.

```powershell
# Use a new output directory. Choose one signing method.
.\desktop\installer\sign.ps1 -App .\LovelyClipboard.exe -OutputDirectory .\dist\signed -TimestampServer $tsa -Thumbprint $certThumbprint
.\desktop\installer\sign.ps1 -App .\LovelyClipboard.exe -OutputDirectory .\dist\cloud -TimestampServer $tsa -SigningDlib $clientLibrary -Metadata $profileJson
```

Verify the signed build and replace the release checksums before publishing another version. A trusted signature identifies the publisher. [Microsoft documents how SmartScreen also uses reputation](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/smartscreen-reputation).

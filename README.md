# LovelyClipboard

Search, pin and reuse clipboard history from the menu bar or tray. LovelyClipboard is written in [Love](https://github.com/fire17/Love/tree/love/love) and uses native desktop APIs. Built apps run without the compiler.

**[Download the Windows installer](https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.2/LovelyClipboard-Setup.exe)** · [Portable EXE](https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.2/LovelyClipboard.exe) · [SHA-256](https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.2/Windows-SHA256SUMS.txt)

Windows 10/11 x64 preview. Open the installer once. It includes everything needed to run the app, creates a Start Menu shortcut and enables launch at login. No compiler, SDK or administrator account is required. The Windows files have no Authenticode signature. [Installation details](desktop/installer/README.md).

[Guide](Guide.md) · [Build](Guide.md#build-from-source) · [Benchmarks and test scope](Verification.md) · [Encrypted archives](Archive/README.md) · [Love Apps](https://github.com/fire17/love-apps)

| Platform | Open history | Capture and restore |
| --- | --- | --- |
| macOS 14+ on Apple silicon | Control Shift Command C | Text, rich text, images and file references. Optional automatic paste. |
| Windows x64, experimental | Ctrl Alt Shift C | Plain text. Press Esc to keep recording in the tray. |
| Linux x64, experimental | Tray or task switcher | Plain text. Tested with GTK 3 on X11. |

**Before first launch** · Recording and launch at login start enabled. The Mac app automatically imports active Maccy history once, using a read-only connection. Both apps can run together. Use the tray to pause recording, change startup settings or inspect the index.

History stays **unencrypted on disk** with no default retention limit. Review the [privacy and storage guide](Guide.md#privacy-and-limits). The optional archive utility requires an explicit backup command and a separate personal private repository. Keep history, keys and backups out of this source repository.

### Windows quick start

Copy some text, then open the clipboard icon by the clock. Type to search, press Enter to restore an item and use Ctrl V to paste. Right-click the tray icon or use the gear for startup, pause and flash settings. Press Esc to hide the panel. Quit a previous version before updating. The Windows picker is rendered with native controls and GDI, with no web view.

![Native Windows panel with synthetic history](Tests/Windows-picker.png)

[Native Windows test results](https://github.com/fire17/lovely-clipboard/actions/runs/52792050798) · [Memory measurements](Verification.md#windows-preview-2)

## Try the tests

On macOS, follow the [toolchain instructions](Guide.md#build-from-source). Run the compiler checks and the native clipboard tests with synthetic data.

```sh
export OUTPUT_DIR="$(mktemp -d)"
./build.command check
./build.command test
./build.command
"$OUTPUT_DIR/LovelyClipboard.app/Contents/MacOS/LovelyClipboard" --test
```

The native test uses a private pasteboard and temporary database. For more coverage, see the [migration test](Tests/migration.command), [large-transfer test](Tests/transfer.command), [archive simulation](Archive/README.md#local-tests) and [reproduction steps](Verification.md#reproduce-the-lovelyclipboard-checks).

## For agents

Start with the example above. Read the relevant source and tests before changing anything. Use a scratch directory for generated outputs and report the revision, platform and observed result. Ask before accessing personal data, using paid services or enabling persistent integrations.

## Acknowledgments

[Maccy 2.6.1](https://github.com/p0deje/Maccy/releases/tag/2.6.1) informed the behavior and benchmark comparisons. See the [Maccy license](Maccy-LICENSE), [runtime license](LICENSE) and [third-party notices](THIRD-PARTY-NOTICES.md).

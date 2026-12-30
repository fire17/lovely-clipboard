# LovelyClipboard

A local clipboard history manager in Love. The app logic, native callbacks and automated tests are Love source files with the `.blood` extension. The shell scripts build, link, sign or test the binaries. Each app uses the operating system’s libraries directly. You can run the binaries without installing Love.

The behavior reference was [Maccy 2.6.1](https://github.com/p0deje/Maccy/releases/tag/2.6.1). LovelyClipboard has its own identity, settings, database and default shortcut. On the Mac, it imports active Maccy history once and records new copies independently. This is an independent implementation with partial feature parity.

## Start here

**[Download the Windows installer](https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.5/LovelyClipboard-Setup.exe)** · [Portable EXE](https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.5/LovelyClipboard.exe) · [SHA-256](https://github.com/fire17/lovely-clipboard/releases/download/v1.1.0-windows.5/Windows-SHA256SUMS.txt)

Windows 10/11 x64 preview. Open the installer once. It includes everything needed to run the app, creates a Start Menu shortcut and enables launch at login. No compiler, SDK or administrator account is required. The Windows files have no Authenticode signature. [Installation details](desktop/installer/README.md).

| System | Open | Recall an item |
| --- | --- | --- |
| Apple silicon, macOS 14+ | `LovelyClipboard.app` | Click the clipboard in the menu bar or press **Control Shift Command C**. Start typing, use the arrow keys, then press Return. |
| Windows x64 | `LovelyClipboard.exe` | Use **Ctrl Alt Shift C** in a text field and press Enter to paste. Opening from the tray copies instead. |
| Linux x64 with glibc 2.34+ and GTK 3 | `./LovelyClipboard-linux-x64` | Use the open window or task switcher. Press Enter, then Ctrl V in the destination. Keep the app running while using the clipboard. |

On Linux, preserve the executable bit when transferring the file. If needed, run `chmod +x LovelyClipboard-linux-x64`. The Linux build was tested on X11. Wayland compositors may restrict background capture. On Windows, if another application has the shortcut, use the taskbar instead.

### Startup and activity

Put the app in a permanent location before the first launch. On macOS, use `/Applications`. The Windows installer places the app in a fixed per-user directory. Portable Windows and Linux builds register the executable at its current path on first launch. Startup happens when the desktop user signs in. It does not run a service while the computer is at the login screen.

Left-click the tray item for history. Right-click it for **Launch at login**, **Pause recording**, **Flash on clipboard activity**, **Index details** and Quit. A green flash marks a recorded copy and blue means a restore. Orange marks a pause or a management action. The Mac also uses red for import or export failure. On macOS, further controls are in Preferences. Windows uses a current-user Run entry. Linux writes an XDG autostart desktop entry and uses a GTK status icon. The Linux Settings button remains available when the desktop does not provide a compatible tray. To relocate a Windows or Linux binary, turn launch at login off, move it and enable it again.

### Continue from Maccy

The Mac checks both the sandboxed and conventional Maccy storage locations and opens the source read-only. The import brings over active items, attached representations, timestamps, pins, app names, titles and use counts. It skips orphaned database records. macOS can ask permission to read another application’s data. Import runs in the background. Every completed item has a migration marker so an interrupted import can resume on relaunch. Once it finishes, deleting or archiving a clip does not bring it back on the next launch. This is a one-time transfer. New copies made while LovelyClipboard is closed are not synced back from Maccy.

The app carries over compatible capture and search preferences where macOS makes them available. It keeps the separate shortcut, login preference and unlimited retention settings. Both managers can run together. There is no shared database or two-way synchronization.

### Mac controls

| Action | Default control |
| --- | --- |
| Paste selection, copy only, paste as plain text | Return, Option Return, Shift Return |
| Pick one of the first ten unpinned results | Command 1 through Command 0 |
| Pin or unpin the selection | Option P |
| Recall a pin | Command with the indicated letter |
| Delete selection | Option Delete |
| Clear unpinned items after confirmation | Option Command Delete |
| Include pins when clearing | Add Shift to the clear command |
| Pause or resume recording | Option-click the menu icon |
| Skip the next copy | Shift Option-click the menu icon |
| Open settings or quit while history is open | Command comma or Command Q |

Automatic paste needs **System Settings → Privacy & Security → Accessibility**. Without access, LovelyClipboard copies the item and you can press Command V. The first automatic paste attempt offers to open settings. The General pane can switch the default to copy only. The application does not grant itself permissions. Launch at login starts enabled and can be turned off.

The Mac build supports Unicode text, RTF, HTML, file URLs, PNG and TIFF. File entries refer to the original files. Moving or deleting the originals can break those entries. It supports exact substring, fuzzy, regular expression and mixed search. Search uses the title or alias. New automatic titles use up to 256 UTF-16 units. Imported titles are preserved. Page Up and Page Down navigate result pages when the history exceeds 1,024 records. Searches scan beyond the current page on a background queue. Fuzzy sorting applies within each result page. Large formatted items need a plain-text representation for an immediate plain-text restore.

### Finding the Windows tray icon

After setup press **Esc** to hide the window and keep recording. Drag the title to move the panel. The gear opens tray settings, the trash can clears unpinned entries after confirmation, the info button shows index details and the power button quits. Ctrl comma opens settings and Ctrl Q quits. Look for the clipboard next to the clock or in the hidden icons menu. Left-click for history. Right-click to toggle **Launch at login**, **Flash on clipboard activity** or **Pause recording**. Green means captured text, blue means a restored item and orange indicates pause. Use **Ctrl Alt Shift C** to reopen history.

The hotkey opens a floating picker next to the pointer, inside the monitor work area. Hover over a row and click once, or choose with the arrows and Enter. Escape, another press of the shortcut or switching windows dismisses the picker. Right-click a row for Copy, Paste, Pin or Delete. The first unpinned result gets Ctrl 1. Pins use the Alt letters shown beside them.

**Paste after hotkey selection** starts enabled. Alt Enter reverses that preference for one choice. Opening from the tray or installer copies only. When pasting, the app checks the previous process, window, focused control and clipboard sequence before sending a native paste command to standard text fields or Ctrl V to custom controls. Those checks cannot distinguish two documents within a shared control. Elevated applications and some custom controls may block automatic input. Use Ctrl V manually if needed.

If setup fails, note the exact message, Windows version and whether the installer or portable app was opened. Check the SHA-256 hash against the [manifest](Signatures/Windows-SHA256SUMS.txt). Please leave clipboard entries, local paths and personal information out of reports. The GitHub source archives are for developers.

### Windows and Linux controls

These two builds currently handle **plain text only**. Both support a searchable history, pinning, deduplication, pause, deletion and clearing unpinned items. New search previews cover the first 256 UTF-8 bytes per item. Use Ctrl 1 through Ctrl 9 to recall a result, Alt P to pin and Alt Backspace to delete. Escape hides or minimizes the window. On Linux, closing the window exits the monitor. Linux has no global shortcut or automatic paste. Both builds lack the Mac rule editor.

## Privacy and limits

History is local and **unencrypted**. Anyone with access to the account may be able to read it. Use pause before copying secrets. The Mac ignores concealed, transient, generated and Maccy-marked items. It marks its own restores as generated. Windows checks the clipboard monitor exclusion marker. Linux checks several password-manager and temporary content types. Applications may omit these markers. App attribution on macOS uses the frontmost application. Pausing or clearing LovelyClipboard does not control other clipboard managers. Clearing history is not a secure erase.

| System | Default local storage |
| --- | --- |
| macOS | `~/Library/Application Support/LovelyClipboard/` |
| Windows | `%LOCALAPPDATA%\LovelyClipboard\` |
| Linux | `$XDG_DATA_HOME/LovelyClipboard/` or `~/.local/share/LovelyClipboard/` |

There is no built-in retention count or payload-size ceiling by default. If you choose a limit in Mac Storage settings, the oldest unpinned entries expire first. Lowering a limit can remove entries right away. Free space, available memory, operating system transfer limits, database and file formats still apply. Without an optional limit, storage grows over time. Bursts can outpace polling and bounded queues.

For a very large clip, right-click the item on macOS and choose **Save as File…**. This writes its primary representation to disk. For a group it exports the first item. In the macOS 14.4 test, the system pasteboard rejected a 513 MiB test transfer even through a direct AppKit call. LovelyClipboard kept the full payload and verified an identical file export. It offers file export before trying a single representation above 512 MiB. A deferred transfer needs the supplying app to stay open until another app requests it.

## Inspect the index

Use the tray’s **Index details** action to see entry and pin counts, searchable text size, payload size and index overhead. On macOS, the report includes migration progress, type counts and SQLite page totals. It counts the table of metadata and its indexes once, separately from stored bodies. File groups reference URLs. The app does not read their file contents or run OCR.

The installed Mac app also supports these read-only commands. The second lists metadata including source app IDs without printing the body or title. The last is intended for checking the initial migration. Subsequent edits, new copies or deliberate deletion can produce differences.

```sh
app=/Applications/LovelyClipboard.app/Contents/MacOS/LovelyClipboard
"$app" --stats
"$app" --index
"$app" --login-status
"$app" --verify-import
```

## Optional encrypted archive

The [private GitHub backup guide](Archive/README.md) explains how to save encrypted snapshots, search local and archived titles together, restore individual clips and offload verified old entries. This is a separate macOS command-line tool. There is no automatic upload. The remote transport was tested with a local simulation only. Keep the key separate from the repository and retain a recoverable offline copy.

## How it stays small

* Mac capture, interactive reads, large-history searches and image work have separate dispatch queues and SQLite connections. The default 100 ms check reads the pasteboard change count. Expensive work starts on a change. A new selection or a changed clipboard can invalidate an outstanding restore. The Mac checks the destination application again before posting a paste.
* The Mac separates the short search index from compressed small records. Above 256 KiB it stores each representation separately, memory maps on demand and advertises data through a lazy pasteboard provider. A few sampled ranges narrow duplicate candidates. A complete equality check decides whether to merge. The file deletion journal survives interrupted writes.
* Mac content caches favor repeated use. Recent small items get a 512 KiB target, frequently used ones 2 MiB, and downsampled thumbnails 3 MiB. These are evictable cache targets. The Mac keeps up to 1,024 title records in the current page and recycles visible rows. It releases the active page on close. Thumbnail and preview jobs check cancellation tickets.
* Windows uses clipboard notifications. Linux uses ownership changes and asynchronous GTK requests. Both keep short previews, separate item files and a small cache for repeated restores. A bounded worker handles persistence. Linux asks the allocator to return unused pages after large transfers.
* Some work stays synchronous, including menu metadata reads, local filtering, OS clipboard calls and rendering. The OS, source app, image decoder and receiving app can allocate additional memory. The benchmarks do not establish a universal latency or peak-memory bound.

See [verification and measurements](Verification.md) for the measured results and test scope.

## Build from source

The scripts use zsh, the macOS SDK, LLVM 20 and the [Love compiler](https://github.com/fire17/Love/tree/love/love). They look for `lovec` on PATH. To use the Love Lens SDK, set `LOVE_COMPILER` to the absolute path of its `love` wrapper. Version 1.1 was built with Blood 0.0.26 through that wrapper. Set `LOVE_CLANG` if LLVM 20 is installed elsewhere. The desktop builds use Zig 0.15.2 for Linux and x86_64-w64-mingw32-gcc for Windows. Both cross-build scripts run from macOS. The default output is the parent of this source folder. Use a separate output directory to keep the signed release intact. Each invocation removes its temporary build files on exit. Set `BUILD_DIR` to a dedicated cache directory to reuse compiler outputs across builds.

```sh
export OUTPUT_DIR="$(mktemp -d)"
./build.command check
./build.command test
./build.command
./desktop/build.command windows-x64
./desktop/build.command linux-x64
```

For Developer ID signing, set `SIGN_ID` to a signing identity available in the login keychain before running `./build.command`. With no identity the Mac build uses an ad hoc development signature. Desktop rebuilds require fresh signatures. The release ships no private keys. The compiler runtime notices and Maccy license are included in this folder.

# LovelyClipboard

A local clipboard history manager in Love. The app logic, native callbacks and automated tests are Love source files with the `.blood` extension. The shell scripts build, link, sign or test the binaries. Each app uses the operating system’s libraries directly. You can run the binaries without installing Love.

The behavior reference was [Maccy 2.6.1](https://github.com/p0deje/Maccy/releases/tag/2.6.1). LovelyClipboard has its own identity, settings, database and default shortcut. It starts with the next clipboard change. It does not import Maccy history. This is an independent implementation with partial feature parity. The requested design pass is still on hold.

## Start here

| System | Open | Recall an item |
| --- | --- | --- |
| Apple silicon, macOS 14+ | `LovelyClipboard.app` | Click the clipboard in the menu bar or press **Control Shift Command C**. Start typing, use the arrow keys, then press Return. |
| Windows x64 | `LovelyClipboard.exe` | Use **Ctrl Alt Shift C** or the window. Press Enter, then paste with Ctrl V in the destination. |
| Linux x64 with glibc 2.34+ and GTK 3 | `./LovelyClipboard-linux-x64` | Use the open window or task switcher. Press Enter, then Ctrl V in the destination. Keep the app running while using the clipboard. |

On Linux, preserve the executable bit when transferring the file. If needed, run `chmod +x LovelyClipboard-linux-x64`. The Linux build was tested on X11. Wayland compositors may restrict background capture. On Windows, if another application has the shortcut, use the taskbar instead.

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

Automatic paste needs **System Settings → Privacy & Security → Accessibility**. Without access, LovelyClipboard copies the item and you can press Command V. The first automatic paste attempt offers to open settings. The General pane can switch the default to copy only. The application does not grant itself permissions. Launch at login is optional.

The Mac build supports Unicode text, RTF, HTML, file URLs, PNG and TIFF. File entries refer to the original files. Moving or deleting the originals can break those entries. It supports exact substring, fuzzy, regular expression and mixed search. Search uses the title or alias, up to 1,000 UTF-16 units for an automatic title. A file group has a limit of 1,024 members. Large formatted items need a plain-text representation for an immediate plain-text restore.

### Windows and Linux controls

These two builds currently handle **plain text only**. Both support a searchable history, pinning, deduplication, pause, deletion and clearing unpinned items. Search covers the first 512 UTF-8 bytes per item. Use Ctrl 1 through Ctrl 9 to recall a result, Alt P to pin and Alt Backspace to delete. Escape hides or minimizes the window. Closing it exits the monitor. There is no Linux global shortcut, no automatic paste on these builds and no Mac-style rule editor.

## Privacy and limits

History is local and **unencrypted**. Anyone with access to the account may be able to read it. Use pause before copying secrets. The Mac ignores concealed, transient, generated and Maccy-marked items. It marks its own restores as generated. Windows checks the clipboard monitor exclusion marker. Linux checks several password-manager and temporary content types. Applications may omit these markers. App attribution on macOS uses the frontmost application. When text exclusion patterns are active, the Mac skips items above 8 MiB to avoid incomplete checks. Pausing or clearing LovelyClipboard does not control other clipboard managers. Clearing history is not a secure erase.

| System | Default local storage |
| --- | --- |
| macOS | `~/Library/Application Support/LovelyClipboard/` |
| Windows | `%LOCALAPPDATA%\LovelyClipboard\` |
| Linux | `$XDG_DATA_HOME/LovelyClipboard/` or `~/.local/share/LovelyClipboard/` |

The default limit is 999 entries and 256 MiB of payload. Metadata, SQLite journals and temporary writes take extra space. Pins survive normal eviction and can prevent new items from fitting. Mac settings allow 25 to 999 items and 64 MiB to 2 GiB. A single Mac capture is limited to the smaller of the content budget and 512 MiB. Windows reads at most 64 MiB of UTF-16 clipboard allocation. Linux accepts up to 128 MiB of UTF-8. Bursts can outpace polling, the OS clipboard or bounded queues. A large deferred restore needs the supplying app to stay open until the receiving app requests it.

## How it stays small

* Mac capture, interactive reads and image work have separate dispatch queues and SQLite connections. The default 100 ms check reads the pasteboard change count. Expensive work starts on a change. A new selection or a changed clipboard can invalidate an outstanding restore. The Mac checks the destination application again before posting a paste.
* The Mac separates the short search index from compressed small records. Above 256 KiB it stores each representation separately, memory maps on demand and advertises data through a lazy pasteboard provider. A few sampled ranges narrow duplicate candidates. A complete equality check decides whether to merge. The file deletion journal survives interrupted writes.
* Mac content caches favor repeated use. Recent small items get a 512 KiB target, frequently used ones 2 MiB, and downsampled thumbnails 3 MiB. These are evictable cache targets. The history panel recycles visible rows and releases the index on close. Thumbnail and preview jobs check cancellation tickets.
* Windows uses clipboard notifications. Linux uses ownership changes and asynchronous GTK requests. Both keep short previews, separate item files and a small cache for repeated restores. A bounded worker handles persistence. Linux asks the allocator to return unused pages after large transfers.
* Some work stays synchronous, including menu metadata reads, local filtering, OS clipboard calls and rendering. The OS, source app, image decoder and receiving app can allocate additional memory. The benchmarks do not establish a universal latency or peak-memory bound.


## Build from source

The scripts use the local Love Lens `love` wrapper (Blood 0.0.26), LLVM 20, the macOS SDK and zsh. Set `LOVE_COMPILER` to the absolute path of that wrapper on another machine. Set `LOVE_CLANG` if LLVM 20 is installed elsewhere. The desktop builds use Zig 0.15.2 for Linux and x86_64-w64-mingw32-gcc for Windows. Both cross-build scripts run from macOS. The default output is the parent of this source folder. Use a separate output directory to keep the signed release intact.

```sh
export OUTPUT_DIR="$(mktemp -d)"
./build.command check
./build.command
./desktop/build.command windows-x64
./desktop/build.command linux-x64
```

For Developer ID signing, set `SIGN_ID` to a signing identity available in the login keychain before running `./build.command`. With no identity the Mac build uses an ad hoc development signature. Desktop rebuilds require fresh signatures. The release ships no private keys. The compiler runtime notices and Maccy license are included in this folder.

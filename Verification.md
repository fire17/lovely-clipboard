# LovelyClipboard 1.1 and Maccy 2.6.1

The head-to-head test used a Mac with an Apple M3 Max and macOS 14.4. Each app had the same 999 synthetic text entries. The history panel was set to 450 by 800 points with source icons off. Both apps used their own native UI. No personal entries or search terms appear in the benchmark data.

## Results

| Measurement | Maccy | LovelyClipboard |
| --- | ---: | ---: |
| First panel open, median of 5 fresh launches | 177.1 ms | 156.9 ms |
| First panel open, full range | 132.2–264.7 ms | 109.7–311.0 ms |
| Repeat open, median of 20 | 82.5 ms | 25.1 ms |
| Repeat open, 95th percentile | 98.6 ms | 30.9 ms |
| Repeat close, median of 20 | 53.4 ms | 22.8 ms |
| Physical footprint before opening, median of 5 launches | 70.8 MiB | 10.2 MiB |
| Physical footprint with the panel visible, median of 20 repeats | 96.9 MiB | 26.1 MiB |
| Installed app bundle, allocated space | 8,688 KiB | 624 KiB |

LovelyClipboard used about 70% less time for a typical repeat open. Its median pre-open footprint was about 86% smaller. First opens were variable. LovelyClipboard had the slowest individual first open. These results characterize the measured workload. They do not establish a universal speedup, identical features, or how the apps compare on a large image history.

### How the head-to-head test worked

The Maccy executable came from the installed [2.6.1 release](https://github.com/p0deje/Maccy/releases/tag/2.6.1). A temporary app copy received a separate bundle ID and ad hoc signature for isolation. Its compiled app logic was unchanged. The test isolated its home, disabled event capture and automatic updates, and denied access to the normal Maccy history directory. The actual installation stayed in place.

The test copy initialized its SwiftData schema. Each of 999 synthetic rows had one Unicode plain text representation, a unique timestamp and a title of the form `History 123 · Original sample text · 研修`. LovelyClipboard’s importer read this fixture into its own isolated database. The signed release ran in isolated benchmark mode, with a private pasteboard. This avoided reading or replacing the user’s clipboard during the comparison.

An external process sent the same macOS reopen event to each process ID. It polled the on-screen window list until that process gained or lost a panel larger than 260 by 180 points. The timer includes event delivery, app handling and detection. It excludes process launch and does not measure the final rendered pixel or physical keyboard latency. Each app had 2.2 seconds to initialize. After an open, footprint was sampled at 120 ms before requesting a close. There was a 180 ms pause before reopening. Timing used system uptime. Physical footprint came from proc_pid_rusage. It includes process-accounted memory and differs from RSS and total system memory.

The first round included one initial open and 20 repeat opens per app. Four additional rounds measured first opens in fresh processes, alternating which app came first. The first-open statistic uses all five initial opens. The repeat statistics exclude them. Percentiles use nearest rank. [Raw panel measurements](Tests/panel.csv) include every sample in these five rounds.

### Isolated exact search

A separate microbenchmark used the two exact-search implementations on the same 999 titles. Maccy’s [simpleSearch methods](https://github.com/p0deje/Maccy/blob/2.6.1/Maccy/Search.swift) ran in an optimized Swift harness with a minimal title holder. LovelyClipboard’s production filter ran in an optimized Love harness with precomputed lowercase titles. The five queries covered no matches, ten matches, one hundred matches, every row and Japanese text. After one warmup pass the harnesses ran 20 passes each. Every corresponding match count agreed.

| Core filter time | Maccy methods | LovelyClipboard filter |
| --- | ---: | ---: |
| Median | 6.105 ms | 0.020 ms |
| 95th percentile | 10.130 ms | 0.025 ms |

Maccy computes matched string ranges during this step. LovelyClipboard postpones highlight ranges until a row is drawn. The test excludes typing, indexing, UI refresh, throttling, disk reads and search across multiple pages. Treat this as a comparison of the two filtering paths only. [Raw query measurements](Tests/search.csv) include the five queries and all measured passes.

## Size and large-transfer checks

The signed app passed an isolated test with 4,097 text entries plus a 513 MiB synthetic item. The search found an entry outside the visible page and followed a multi-page result. The database reported 516,096 bytes of index and metadata pages, about 126 bytes per entry on this fixture. The figure depends on title length, pins, imported metadata and SQLite page utilization.

The 513 MiB item was recorded and mapped successfully. The private macOS pasteboard returned zero bytes. An independent direct AppKit write of that size also failed. The file export path wrote all 537,919,488 bytes and a complete byte comparison passed. This demonstrates storage and file recovery above the former limit. It does not demonstrate a successful 513 MiB paste.

Two temporary Love processes additionally used a named private pasteboard with 64 MiB of random bytes. The sender wrote the item, drained the allocation pool, cleared app caches, mapped the stored file and advertised the representation. The receiver requested it and computed a full CRC-32. All five lengths and checksums matched. PNG was a format label for opaque data. A separate test captured and thumbnailed a real 37,028,776-byte TIFF.

| Stage | Median | Observed range |
| --- | ---: | ---: |
| Store new clip | 45.37 ms | 25.87–84.67 ms |
| Map stored clip | 2.58 ms | 2.47–2.60 ms |
| Advertise deferred data | 1.55 ms | 1.51–2.12 ms |
| Receiver requests data | 14.49 ms | 13.67–16.52 ms |
| Receiver requests and checks all data | 21.47 ms | 20.72–24.10 ms |

The last row includes the request. The OS may have cached recently written pages. The measurements exclude process launch and destination app decoding. This test used LovelyClipboard only. [Raw transfer measurements](Tests/transfers.csv) and the cross-process test are included.

### Reproduce the LovelyClipboard checks

From this source folder, with the normal instance of LovelyClipboard closed, run the following. The menu tests briefly open windows. The cross-process test needs the compiler in the [build notes](Guide.md#build-from-source). These commands use test data and separate pasteboards. The head-to-head CSV files came from an external comparison harness.

```sh
app="../LovelyClipboard.app/Contents/MacOS/LovelyClipboard"
"$app" --test
"$app" --smoke
"$app" --bench
"$app" --stress
"$app" --capacity
./Tests/transfer.command
./Tests/migration.command
```

The signed release passed Unicode, formatting, multi-file, thumbnail, exclusions, deduplication, pin, clear, exact, fuzzy, regex, mixed, keyboard, preferences, capture, restore and cancellation tests. A delayed restore was rejected after a newer copy. A local Carbon event traversed the registered hotkey handler. The check did not send automatic paste into another application. The stress test’s internal timer stops at AppKit’s displayIfNeeded and is distinct from the external comparison.

## Installation and migration

The [migration test](Tests/Migration.blood) uses a read-only synthetic Maccy database. It interrupts a write after the first pin, reopens the destination, resumes the remaining items and checks that deletion survives another relaunch. It compares the source checksum before and after. It also verifies hot and recent cache selection, promotion, large payload bypass and correct reads after invalidation. The fixture covers orphaned content, multiple representations, a separately stored image payload, Unicode, title fallback and copy metadata.

The signed Mac app was installed under /Applications. The login service reported enabled and the installed executable matched the release byte for byte. No logout or reboot was performed. A separate read-only check compared all active Maccy history rows, attached data, dates, source applications, stored titles, pins and copy counts with their imported records. It found zero missing data and zero metadata differences at the time of migration. Detached records without an active history item were excluded.

## Other platforms and backups

* The Linux x64 executable ran inside an isolated Debian 12 guest with GTK 3, Xvfb and a tray host. The core and storage tests passed. An external X11 client copied two values. After a synthetic search and Enter, a second client read back the older value. Right-clicking the tray and toggling launch at login removed and recreated the XDG autostart entry. The earlier development build also round-tripped 8,388,619 text bytes.
* The Windows x64 executable ran under Wine in a dedicated prefix. [Preview 1](https://github.com/fire17/lovely-clipboard/actions/runs/52790516591) also passed on Windows Server 2022 and 2025 runners, including installation, clipboard capture and restore, startup registration, settings and removal. The core and native control smoke tests passed, including Unicode, list population, background persistence, pinning, repeated restoration and deletion. The executable registered its quoted path and login flag in the current-user Run key. Invoking the startup action twice removed and restored the entry. Actual Windows Explorer tray rendering, a real Windows sign-in, and the physical global shortcut remain unverified.
* The [optional encrypted archive](Archive/README.md) passed local release simulation and native Love storage tests. These included rejecting a public repository, wrong key and modified packs, searching without loading all bodies, preserving changed and pinned data, offloading and restoring multiple representations. No live private repository was created or used for transfers.

## Windows Preview 5

The [public downloads](https://github.com/fire17/lovely-clipboard/releases/tag/v1.1.0-windows.5) passed [both hosted Windows checks](https://github.com/fire17/lovely-clipboard/actions/runs/52794568054). The tests downloaded both EXEs, checked the pinned SHA-256 values, installed without an SDK and checked the Start Menu shortcut, Run entry, opt-out, flash setting, text capture, restore, silent removal, history retention and ordinary reinstall.

The [native picker](Tests/Windows-picker.png) measured 450 × 404 at the test scale. The same eleven synthetic rows gave the same logical dimensions on macOS. Opening with the pointer over the list preserved the first unpinned selection. Moving it selected a different row. Filtering and clearing the search worked. Activating another window dismissed the panel and released the hidden list.

Each host sent the registered Ctrl Alt Shift C chord to a synthetic field. The first opening used that shortcut. Seven more used the corresponding hotkey message. All eight Enter selections pasted into the original field. A separate trial changed focus to a second control in the same window during activation. Neither field received the text. With automatic paste disabled, a single click copied a pin without typing. Escape returned focus, and the power action quit.

| Single process sample | Server 2022 | Server 2025 |
| --- | ---: | ---: |
| Hidden after login command, private bytes | 6,950,912 | 7,168,000 |
| Hidden after login command, working set | 11,218,944 | 15,024,128 |
| Panel with 11 items, private bytes | 7,139,328 | 7,413,760 |
| Panel with 11 items, working set | 11,862,016 | 15,896,576 |

These samples describe one process at each checkpoint. Peaks and large Windows histories were not measured here. The test used Windows Forms on Server. It did not boot a consumer Windows 10 or 11 desktop, inspect the Explorer tray visually, test a mixed-DPI desktop or exercise paste in a browser or elevated application. The picker uses native Windows fonts, keyboard legends and controls. Windows capture currently supports plain text only.

## Windows Preview 2

The [published installer and portable app](https://github.com/fire17/lovely-clipboard/releases/tag/v1.1.0-windows.2) passed [two independent hosted Windows runs](https://github.com/fire17/lovely-clipboard/actions/runs/52792050798). Both downloaded the release, checked hashes, installed without an SDK, verified the shortcut and Run entry, captured two texts and restored the older one through the system clipboard. They toggled startup and flashes, invoked the login command, uninstalled, checked data retention, then reinstalled with the normal launch behavior. The panel opened automatically and preserved an earlier login opt-out.

The synthetic panel measured 450 × 404 pixels at the runner scale. The 11-row fixture selected the first unpinned row. Entering seven characters filtered it to one row. Clearing the field restored 11 rows. The footer power button exited. The screenshot includes test data only.

| Single process sample | Server 2022 | Server 2025 |
| --- | ---: | ---: |
| Hidden after login command, private bytes | 6,905,856 | 7,135,232 |
| Hidden after login command, working set | 11,157,504 | 14,880,768 |
| Panel with 11 items, private bytes | 7,118,848 | 7,385,088 |
| Panel with 11 items, working set | 11,804,672 | 15,745,024 |

These are individual process samples. They measure neither peak allocation nor the Mac physical footprint metric. A real Windows 10 or 11 desktop login, global shortcut and visual feedback inside the Explorer tray still need human verification. The Windows picker uses Windows fonts, shortcuts and text-only capture.

## Signatures

The Mac app has an embedded, timestamped Developer ID Application signature and the hardened runtime. It was not notarized. The original Windows and Linux binaries have detached Apple signatures that can be checked on macOS. These do not provide Windows Authenticode or native Linux package trust. The first Windows build produced a warning about MSVC linker directives. The cross-build now translates the runtime aliases for GNU ld and omits the PE timestamp.

The [SHA-256 manifest](Signatures/SHA256SUMS) covers the local distribution, including Windows Preview 5. Public Windows downloads have a separate [manifest](Signatures/Windows-SHA256SUMS.txt) for the installer and portable app. The source repository excludes binaries and their detached signatures. With a copy of the original distribution, run the following on macOS.

```sh
./verify.command /path/to/release /path/to/release/LovelyClipboard-Source/Signatures
```

The script checks the hashes, validates the Mac bundle and checks both detached signatures against the signing team of the pinned Mac executable. The local distribution passed all three checks. Its Mac executable measures 587,984 bytes, Windows Preview 5 911,872 bytes and Linux 780,488 bytes. A local rebuild can differ due to signatures, timestamps or toolchain versions.

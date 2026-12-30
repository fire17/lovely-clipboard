# Optional encrypted archive

Use this standalone macOS tool to back up LovelyClipboard, search archived titles alongside local history, and return individual items to the app. It adds no process, background uploads or permanent archive index to LovelyClipboard. The app continues to work without it.

**Uploads are opt-in.** Running `backup` publishes a full encrypted snapshot of your current history, including pins and any history previously imported from Maccy, to the personal private GitHub repository you name. Review your history first. Local deletion does not remove old backups. Keep an independent offline backup and key copy before offloading anything.

## One-time setup

Use a dedicated private GitHub repository owned by your personal account, initialized with at least one commit. The tool checks ownership and visibility, rejects forks and organization repositories, and never creates a repository. Use a repository without collaborators or automation that can distribute its contents.

The tool uses macOS zsh, SQLite with SHA-3, OpenSSL, GnuPG 2.4, jq and the GitHub CLI. In Terminal, change to this Archive directory. If needed, install missing commands with `brew install gnupg jq gh` and sign in with `gh auth login`.

Replace `YOUR-ACCOUNT` and the repository name. Keep the two exports for later sessions. Choose an existing private directory for the key file outside any Git checkout and outside your clipboard history.

```sh
export LOVELY_REPO="YOUR-ACCOUNT/lovelyclipboard-backups"
export LOVELY_KEY="$HOME/Library/Application Support/LovelyClipboard-archive.key"
./archive.command init
```

The command creates a random 256-bit secret with mode 0600. Save a second copy in a safe offline location. Never share the key or commit it to GitHub. Losing every copy makes restoration impossible.

## Back up and inspect

Quit LovelyClipboard for backup, restore and offload operations. Keep it closed until the command exits. Use `list` to see the snapshot IDs. Replace `TAG` in the examples with the exact ID printed by backup.

```sh
./archive.command backup
./archive.command list
./archive.command inspect TAG
./archive.command verify TAG
```

`inspect` shows text, image, file and pin counts, payload size, temporary SQLite catalog bytes, encrypted catalog bytes, and pack count. Each backup is independent. Repeated full snapshots can use significant bandwidth and remote space. Backup immediately checks the downloaded catalog. Verify downloads every pack, checks integrity against its catalog and validates stored body digests. Offload includes this check automatically.

## Search and restore

```sh
./archive.command search --include-local
./archive.command search TAG --show
./archive.command restore TAG 42
```

Type your search when prompted. Avoid entering sensitive queries on a shared terminal. The first example searches local history and every published snapshot. The second limits the query to one snapshot and shows matching titles, aliases and app identities. Without `--show`, results contain identifiers and metadata. The JSON fields `snapshot` and `id` identify the restore command arguments. Local matches carry the label `local`. Separate snapshots can return the same clip more than once.

Search checks literal substrings in saved titles, aliases and source bundle IDs. ASCII case is ignored. Other scripts match literally. Large text is searchable through its stored title. File references retain their URLs. The files they point to are outside the archive.

Queries run locally after downloading and decrypting one catalog at a time. No search term is sent to GitHub. Payload packs are fetched only for verification, offload or restore. A restore adds a new local row and checks every reconstructed external file before inserting it. A conflicting pin shortcut is cleared. The next launch shows the restored copy. On a new Mac, launch LovelyClipboard once and quit to initialize the database before restoring.

## Reclaim space deliberately

```sh
./archive.command offload TAG 90
```

This previews how many unpinned records were last used over 90 days ago and still match the snapshot. For best assurance, restore and inspect a representative item before deleting anything. To proceed after reviewing the count, run the explicit removal command.

```sh
./archive.command offload TAG 90 --remove-verified
```

The tool re-downloads and verifies the archive, checks local files, then rechecks matching metadata and bodies in a SQLite write transaction. It keeps changed, newer, missing and pinned entries. SQLite attempts to reclaim unused pages. The normal app cleanup queue reclaims deleted external files after restart. Regular local search then excludes those rows. Small import tracking IDs stay on this Mac. This utility never opens Maccy’s own database. Use `search --include-local` to include archived matches. This is a separate command-line search, with no menu integration yet.

## Privacy and provider limits

The [GnuPG symmetric encryption command](https://www.gnupg.org/documentation/manuals/gnupg/Operational-GPG-Commands.html) protects the catalog and payloads with AES-256. Only encrypted assets reach GitHub. Snapshot timestamps, asset names, sizes and repository activity are visible to GitHub and anyone with access. A private repository can become public or be deleted. Keep account access and key backups separate.

The tool creates temporary plaintext in an owner-only directory and removes it on normal completion and handled errors. Process termination or a crash can leave temporary data behind. Deletion is not a secure erase. The app’s ordinary history stays unencrypted. Allow temporary disk space for a catalog and a working pack, plus the complete restored item for a restore.

The [GitHub release limits](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases#storage-and-bandwidth-quotas) apply. The tool groups content into roughly 64 MiB encrypted assets and creates sibling volumes after 900 packs. Keep the main and sibling releases together. A compressed encrypted catalog must fit one release asset. Interrupting an upload can leave a draft or orphaned sibling releases. The command never automatically deletes releases or working clips after backup. A later upload uses a fresh ID.

## Local tests

```sh
./test.command
./test.command --native
```

Both tests use a temporary local simulation of GitHub release storage and synthetic data. The first checks private-repository enforcement, catalog-only search, malformed input, incorrect keys and tampering, preservation of modified and pinned entries, and selective restoration across pack boundaries. The second requires the Love toolchain described in the [build notes](../Guide.md#build-from-source). It creates real Love storage records, archives and offloads them, then checks equality in a fresh Love process after garbage collection. Both passed locally. Live GitHub publication and download remain untested.

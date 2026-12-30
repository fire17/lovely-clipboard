# LovelyClipboard

Keep a searchable clipboard history close at hand. Inspect the Mac app and experimental desktop ports.

[Love Apps](https://github.com/fire17/love-apps) · [Love language and SDK](https://github.com/fire17/Love/tree/love/love)

## Try it

Read the storage and search code. Test with synthetic items and explain what survives a restart.

From this checkout, with the prerequisites below in place, run

```sh
./build.command test
```

The native ports differ. Avoid the system clipboard during tests. Treat history as sensitive local data.

The [Mac app](clip) uses AppKit and SQLite. For macOS 14 on Apple silicon, use LLVM 20 and the Love SDK. Set LOVE_COMPILER to the absolute compiler path and run `./build.command` after testing. See [desktop/build.command](desktop/build.command) for the experimental Zig cross-builds. Review storage and exclusion settings before using real clipboard data. See [Maccy attribution](Maccy-LICENSE).


## For agents

Start with the example above. Read the relevant source and tests before changing anything. Use a scratch directory for generated outputs and report the revision, platform and observed result. Ask before accessing personal data, using paid services or enabling persistent integrations.

[Platform controls, storage and build guide](Guide.md) · [Transfer test](Tests/Transfer.blood)


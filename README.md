# MCL — Minecraft Java Edition launcher for iOS

MCL is being developed as a Minecraft: **Java Edition** launcher for iPhone and iPad. Bedrock launching is not part of the project.

## Current repository status

This commit adds the first Java-oriented account foundation:

- Local offline-profile creation, selection, and deletion.
- Java-compatible offline UUID calculation using the MD5 name UUID for `OfflinePlayer:<username>`.
- Username validation matching the usual Java username character/length constraints.
- No Bedrock URL scheme or Bedrock launch action.
- Play remains disabled until a real Java runtime/launcher engine is integrated.

**This is not yet a playable Minecraft launcher.** The current MCL target does not bundle or invoke a Java runtime, download game assets, authenticate Microsoft accounts, or launch a Minecraft version. The UI explicitly reports that limitation rather than pretending the game can start.

## Planned Java engine

The intended engine integration is [Amethyst iOS](https://github.com/AngelAuraMC/Amethyst-iOS), an iOS Java Edition launcher based on PojavLauncher. Before integrating it, the project needs a deliberate build-system and licensing review: Amethyst uses native libraries, Java runtimes, submodules, entitlements, and a Makefile/Xcode build setup that cannot be replaced by simply copying a Swift file.

Integration checklist:

1. Vendor or add Amethyst iOS as a pinned, recursive Git submodule; preserve its license and third-party notices.
2. Adapt its Xcode/Makefile build to produce and embed the required iOS frameworks, native libraries, and Java runtime in MCL.
3. Connect MCL's offline account model to the engine's offline authentication/session API.
4. Add Microsoft OAuth/device authentication and secure token storage for licensed accounts.
5. Connect version selection, game-file downloads, Java arguments, rendering, controls, and logs.
6. Implement signing/entitlements and test JIT enablement on real supported devices.
7. Enable the Play button only after the engine reports that a selected profile and game installation are launch-ready.

## Offline account limitations

Offline mode is intended for local testing and servers that explicitly allow offline-mode identities. It does not prove Minecraft ownership, grant access to paid content, or work on servers that require Microsoft-authenticated accounts. Offline UUIDs are not interchangeable with authenticated Microsoft profile UUIDs.

## Build

The GitHub Actions workflow currently builds the lightweight SwiftUI MCL shell for the repository's configured iOS 27 deployment target. A successful shell build is **not** evidence that Minecraft Java can run.


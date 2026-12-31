# Java engine integration notes

## Upstream engine

Use [AngelAuraMC/Amethyst-iOS](https://github.com/AngelAuraMC/Amethyst-iOS) as the candidate Java runtime/launcher engine. Review the upstream license, submodules, release status, build scripts, entitlements, and bundled third-party licenses before vendoring.

## Required integration boundary

MCL should own its SwiftUI experience and account selection. The engine adapter should expose explicit operations similar to:

- enumerate installed Minecraft versions
- install/download a selected version
- report whether the selected version is launch-ready
- launch a selected version with an account/session
- stop the game and expose logs/errors

Do not call `minecraft://`; that scheme opens Bedrock and is not a Java launch API.

## Offline account identity

For a username `PlayerName`, Java offline mode derives the UUID from the MD5 name UUID of UTF-8 bytes for:

```
OfflinePlayer:PlayerName
```

The current `OfflineAccount.javaUUID` implementation follows that UUID v3 construction. The engine still needs to accept an offline session and use the same username/UUID when constructing the game launch session.

## Microsoft accounts

Use the engine's supported Microsoft authentication flow. Do not collect Microsoft passwords in MCL, and do not store access/refresh tokens in UserDefaults. Use the platform browser authentication flow and Keychain-backed secure storage.

## JIT and signing

Amethyst's upstream documentation states that it uses JIT for usable performance and that iOS requires a supported JIT-enabling workflow. Review its current installation/JIT documentation and test the actual signed app on-device. An unsigned CI IPA is not directly installable and a normal distribution signature may not provide the entitlements the engine needs.

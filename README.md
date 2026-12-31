# MCL — Minecraft Java Edition launcher for iOS

MCL is a custom iOS/iPadOS launcher project targeting iOS 27+, with a neon-themed SwiftUI interface and a local offline-profile foundation.

## What is in the current app shell

- Aura-inspired dark/neon launcher dashboard.
- Offline profile create/select/delete.
- Java offline-mode UUID calculation.
- Controls settings screen with presets, button scale/opacity, left-handed preference, CPS and coordinate toggles.
- Persistent Minecraft version and loader selection UI (Vanilla, Fabric, Forge, NeoForge, Quilt).
- Content Library UI sections for Mods, Modpacks, Shaders (including planned Iris support), Resource Packs, Datapacks and Worlds.
- Settings and launcher roadmap screens.
- No Bedrock URL scheme or Bedrock launch action.

**Important: this is still a launcher shell, not a playable Java launcher.** The version/loader selector and Content Library are currently UI scaffolding: selections are stored locally, but loader metadata is not queried and no game, loader, modpack, mod, shader or resource pack is downloaded or installed yet. Iris is planned for compatible Fabric profiles. The controls screen currently stores and previews preferences; it does not yet draw a live in-game joystick or send touch events to Minecraft. The Play button is not enabled because no Java engine has been embedded.

## Target architecture

Use [Amethyst iOS](https://github.com/AngelAuraMC/Amethyst-iOS), the current Pojav-derived iOS Java launcher engine, as the runtime/renderer/input foundation. It already advertises Minecraft version support, customizable touch controls, keyboard/mouse and controller support, and Microsoft account support. Review upstream licensing and build instructions before integrating it.

The intended final experience:

1. Bundle a compatible Java runtime and required native libraries in the MCL IPA. Users should not need to install a separate runtime app.
2. On first launch, MCL downloads the selected Minecraft version metadata, client jar, libraries, assets, and required version files from the official Minecraft metadata/content endpoints. Users select versions in MCL; no separate browser download is needed.
3. Keep the game download separate from the launcher/runtime package. Minecraft game files are fetched on demand; do not redistribute Mojang game binaries in this repository or CI artifact.
4. Connect offline profiles to the engine's offline session API and Microsoft accounts to the upstream OAuth flow. Store credentials securely in Keychain, never UserDefaults.
5. Connect control preferences to the actual in-game touch overlay and persist its layout.
6. Enable Play only when the runtime, game installation, account, and JIT/signing requirements are satisfied.

## Offline profile limitations

Offline mode does not authenticate Minecraft ownership, grant paid content, or work on servers that require authenticated Microsoft accounts. Some servers explicitly allow offline-mode identities; others reject them.

## Build status

GitHub Actions currently builds the SwiftUI shell. A successful IPA build does not mean Minecraft Java can run. The current workflow does not yet compile or package Amethyst, a Java runtime, or native game libraries.


## MCL Amethyst engine build

The `.github/workflows/build-amethyst.yml` workflow builds the upstream Amethyst iOS launcher as the playable Java engine baseline, while applying the supplied `MCL-icon-1024.png` and setting the iOS home-screen app name to **MCL**. It keeps Amethyst's native Java runtime, renderer, game installer, account flow, and touch-control implementation intact.

The build produces a standard IPA and a TrollStore/JIT package. The latter is intended for compatible TrollStore installation; it is not a generic signed IPA. Open **Actions → Build playable Amethyst Java launcher** and download the artifacts from the newest successful run.

**Branding/integration status:** this is an MCL-branded Amethyst app, not yet a merge of the separate SwiftUI MCL dashboard, offline-profile store, or its custom control-settings screen into Amethyst. The Amethyst launcher UI remains the engine's own UI so its working game-launch path is preserved. The app icon and home-screen name are MCL. A successful CI build verifies packaging, not actual Minecraft gameplay on a device; install it, enable JIT with a compatible method such as StikDebug, and test a game version on the iPhone.

The separate `Build MCL IPA` workflow still builds the SwiftUI prototype only. Do not combine the two IPA files.

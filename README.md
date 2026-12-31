# MCL — Minecraft Java Edition for iOS

MCL is an iOS 27+ project intended to provide a polished red, black and white launcher experience for Minecraft: Java Edition.

## Engine foundation

MCL now tracks the upstream iOS engine source as a pinned Git submodule:

- Upstream: [AngelAuraMC/Amethyst-iOS](https://github.com/AngelAuraMC/Amethyst-iOS)
- Pinned upstream commit: `f98c4133c72d39e06ceac42b57cc4477c52105fc`
- Local path: `Amethyst-iOS/`

Amethyst is a Pojav-derived Minecraft Java launcher with a Java runtime, native rendering/input stack, version installation, account support and configurable touch controls. See the upstream README and wiki for supported devices, signing and JIT requirements.

This is an engine-source integration step, **not yet a playable MCL build**. The existing `MCL/` SwiftUI app is still a UI prototype and its Play button, version picker and control settings are not wired into the Amethyst runtime. The current `.github/workflows/build.yml` builds only that SwiftUI prototype.

## Build and checkout

Clone with submodules:

```sh
git clone --recurse-submodules https://github.com/ebermannm13-max/mclauncher.27.git
cd mclauncher.27
```

If you already cloned the repository:

```sh
git submodule update --init --recursive
```

Read [the engine integration plan](docs/JAVA_ENGINE_INTEGRATION.md) before attempting a device build. Amethyst's own development workflow currently uses its maintainers' self-hosted `J316sAP` runner; the existing MCL GitHub-hosted Xcode workflow is not a substitute for that native build environment.

## Planned playable milestones

1. Build the pinned Amethyst source and all required submodules/native dependencies for iOS.
2. Package its compatible Java runtimes and native libraries into an MCL-branded app.
3. Preserve the user's iOS 27 deployment target, and validate upstream/native compatibility against the iOS 27 SDK.
4. Connect MCL's branding and launcher entry points to Amethyst's real version installer, account/session flow and launch lifecycle.
5. Connect MCL control preferences to the engine's actual on-screen input system.
6. Test on a physical iPhone with a valid signing method and JIT enabled.

Minecraft client JARs and assets must be installed by the launcher from official Minecraft metadata/content endpoints; they are not bundled in this repository or generic CI artifacts.

## Licensing

Amethyst's repository is GPL-3.0 and includes third-party components with their own licenses. Preserve upstream notices and source, audit every bundled dependency, and satisfy the applicable source-distribution and license obligations before distributing MCL binaries. In particular, review the upstream third-party license list for components with unresolved or additional license terms.

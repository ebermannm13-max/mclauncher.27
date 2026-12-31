# MCL Amethyst engine integration

## Current state (honest status)

The Amethyst iOS repository is pinned as a Git submodule at `Amethyst-iOS/`:

- Repository: https://github.com/AngelAuraMC/Amethyst-iOS
- Pinned commit: `f98c4133c72d39e06ceac42b57cc4477c52105fc`
- Submodules declared by upstream: DBNumberedSlider, fishhook, AFNetworking and MobileGlues.

This makes the engine source available in an MCL checkout. It does **not** make the current SwiftUI shell playable. No Amethyst Objective-C/native code is currently linked into the MCL target, and the current IPA workflow does not build the Amethyst Makefile.

## Why the current IPA is not playable

- `MCL/App.swift` is a SwiftUI-only shell.
- Its Play state is informational; there is no engine launch call.
- Version choices are local UI state, not an installed-game manifest.
- Account UI does not create an Amethyst session or perform Microsoft OAuth.
- Control settings are not forwarded to the engine's touch overlay.
- The current GitHub Actions workflow compiles only `MCL.xcodeproj`.

Do not label an IPA from that workflow as a working Minecraft launcher.

## Required native build

The upstream project uses its Makefile to build native libraries, Java launcher components, Java runtimes, app payload and IPA. Its current development workflow checks out submodules recursively and runs `gmake ... dsym package PLATFORM=2`. The upstream workflow uses a self-hosted runner labelled `J316sAP`; that runner is controlled by upstream maintainers and is not automatically available to this repository. A normal GitHub-hosted Xcode runner cannot be assumed to have the same toolchain, SDK setup or dependencies.

First reproduce a successful upstream build on a Mac with the required Xcode/SDK, GNU make, CMake, Java boot JDK and dependencies. Keep the upstream build isolated until it is reproducible. Do not change the existing MCL IPA workflow to claim an engine build before that succeeds.

## Integration strategy

Prefer adapting Amethyst's existing iOS app target and lifecycle rather than trying to embed a second UIApplication/scene inside the current SwiftUI app.

1. Establish a clean upstream build at the pinned revision with all nested submodules.
2. Create the MCL-branded application from the upstream app target: update app display name, icon/assets, bundle identifier, colors and launcher screens while preserving the engine bootstrap and native resources.
3. Preserve the requested iOS 27 deployment target, but verify the upstream project, native dependencies and Java runtime against the iOS 27 SDK. Do not lower the target silently.
4. Wire MCL's account and version screens to the engine's existing account/session and installation APIs. Avoid inventing an adapter until the upstream interfaces have been inspected at the pinned revision.
5. Map the control editor to the upstream touch-control configuration and verify real touch input in a running world.
6. Package only launcher/runtime components in the IPA. Download Minecraft version manifests, client JARs, libraries and assets in-app from official endpoints, with integrity checks and appropriate user licensing.
7. Test a clean install, offline single-player, Microsoft sign-in, a supported server session, app relaunch and JIT on physical hardware.

## Signing and JIT

Amethyst documents JIT as necessary for usable performance. Its README lists StikDebug as a supported JIT route, with an external device and an initial Wi-Fi pairing requirement. The exact signing/entitlement requirements depend on the install method and device/iOS version. A merely unsigned IPA is not install-ready. Follow the upstream JIT guide and verify the resulting signature and entitlements on the actual device.

## Licensing

The upstream Amethyst repository is GPL-3.0. It also lists third-party dependencies with separate licenses; its README flags LWJGLX as having an unclear license. Preserve upstream notices, review each dependency and satisfy GPL/source-distribution obligations before publishing modified binaries or source. Do not remove attribution or license files.

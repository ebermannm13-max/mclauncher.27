# MCL Java engine, runtime, controls and installer integration

## Upstream engine and controls

Candidate engine: [AngelAuraMC/Amethyst-iOS](https://github.com/AngelAuraMC/Amethyst-iOS), the maintained successor to the archived PojavLauncher iOS project.

Upstream features documented in its README include broad Minecraft Java version support, customizable touch controls, keyboard/mouse and controller input, and Microsoft account support. It also documents JIT as necessary for usable performance on iOS. Check upstream docs/issues before pinning a revision.

## Packaging a self-contained app

The user should not have to install a separate Java runtime app. MCL's signed IPA should embed the compatible runtime payload, architecture-specific native libraries, renderer dependencies, and engine resources. This is a substantial native build/integration task; adding a submodule URL alone does not produce a working app.

Keep the IPA and game installation distinct:
- IPA: MCL UI, Amethyst engine, Java runtime(s), native libraries, controls, launcher code.
- First-run in-app install: selected Minecraft version manifest, client jar, libraries, assets and logging configuration.
- Do not put Mojang's copyrighted client jar/assets into the GitHub repository or distribute them as a generic CI artifact. Download them in-app using the official version metadata and the user's own eligible game access where required.

## Touch input

The current MCL controls tab saves user preferences (preset, scale, opacity, handedness, CPS and coordinates). It is only a settings UI preview. The engine adapter must translate these settings to Amethyst's real overlay/layout model and ensure buttons/joystick are active while the game renderer is foregrounded.

## Account/session bridge

Offline UUID uses Java's MD5 name UUID convention for UTF-8 bytes of `OfflinePlayer:<username>`. The selected offline profile must be passed to the engine's offline session implementation; merely showing a UUID in SwiftUI does not launch offline mode.

Microsoft authentication must use the engine's supported OAuth flow and secure token storage (Keychain). Never ask users to type Microsoft passwords into MCL or save bearer/refresh tokens in UserDefaults.

## Installer / one-tap launch

Implement a version manifest browser and download manager inside MCL. Download metadata and game files with integrity/hash validation, resume support, storage checks, progress, cancellation, and clear license/auth errors. Resolve each version's Java requirement to a bundled compatible runtime. The Play button should only enable after the selected version is fully installed and the engine reports launch-ready.

## JIT and signing

Amethyst upstream states that JIT is used for usable performance and requires an appropriate iOS JIT-enabling/signing workflow. Test on a real device with the final signature and entitlements. An unsigned CI IPA is not directly installable and should not be described as ready to play.

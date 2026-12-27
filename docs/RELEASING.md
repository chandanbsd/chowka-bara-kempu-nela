# Releasing

## Make a release

1. Change `config/version` in `project.godot`, then run `python3 tools/make_presets.py`.
2. Add a part for that version at the top of `CHANGELOG.md`.
3. Commit, then push a tag with the same number:

   ```bash
   git tag v0.1.0 && git push origin v0.1.0
   ```

GitHub runs the checks, builds every platform, starts the Mac, Windows and Linux
builds once to see that they run, and publishes them on the Releases page.
GitHub's Macs are scarce. If none comes free within a quarter of an hour, the
release goes out without the Mac and iPhone files. Use *Re-run failed jobs* on
that run later to add them, or build them on your own Mac:

```bash
godot --headless --path . --export-release macOS build/mac/ChowkaBara.zip
tools/release/mac.sh build/mac/ChowkaBara.zip ChowkaBara-0.1.0-macos.dmg
gh release upload v0.1.0 ChowkaBara-0.1.0-macos.dmg
```

Versions that start with `0.` are marked as early releases. To try the builds
without publishing, run the *Release* workflow by hand.

## Signing

Without these, the builds work but show a warning when first opened. Add each as
a repository secret (Settings, Secrets and variables, Actions). The workflow
uses whatever is there.

### Android

Make a key once and keep it safe with its password. **Whoever loses it can
never update the app for people who installed it from here.**

```bash
keytool -genkeypair -v -keystore kempunela.keystore -alias kempunela -keyalg RSA -keysize 4096 -validity 10000
```

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -i kempunela.keystore` |
| `ANDROID_KEYSTORE_PASSWORD` | the password you chose |
| `ANDROID_KEY_ALIAS` | `kempunela` |

### Mac, outside the App Store

Needs the paid Apple Developer Program. In Xcode: Settings, Accounts, Manage
Certificates, add a *Developer ID Application* certificate, then export it.

| Secret | Value |
|---|---|
| `MACOS_CERTIFICATE_BASE64` | `base64 -i certificate.p12` |
| `MACOS_CERTIFICATE_PASSWORD` | the password of that file |

### Apple's check (Mac) and the App Store (iPhone and iPad)

In App Store Connect: Users and Access, Integrations, App Store Connect API, make
a key with the *Admin* role. A key with a lesser role may be refused when signing
for the App Store.

| Secret | Value |
|---|---|
| `APPLE_API_KEY` | the whole text of the `.p8` file |
| `APPLE_API_KEY_ID` | the key's ID |
| `APPLE_API_ISSUER` | the issuer ID above the list of keys |
| `APPLE_TEAM_ID` | from developer.apple.com, Membership |

With these, Mac releases are also checked by Apple and open without a warning.

## Stores

The pictures and films for each store are in `store-assets/`, one folder per
platform. The words are kept in the stores themselves.

**iPhone and iPad.** Create the app in App Store Connect with the bundle ID
`com.chandanbsd.kempunela`. Then send a build in one of two ways. Either way it
shows up under TestFlight after Apple has processed it. *0.3.0 and 1.0.0 were sent
from a Mac in December 2026. The GitHub way has not been run yet.* Apple takes each
version number only once, so raise it before sending another build.

- From your own Mac, with Xcode installed but not opened or signed in:

  ```bash
  tools/release/testflight.sh
  ```

  Add `--check` to only see that Apple knows the key and the app. It needs the
  API key described above in `~/.appstoreconnect/private_keys/AuthKey_<key ID>.p8`,
  and `~/.appstoreconnect/release.env` with:

  ```
  APPLE_TEAM_ID=...
  APPLE_API_KEY_ID=...
  APPLE_API_ISSUER=...
  ```

  `GODOT=<path>` in that file picks the Godot to use. Without it, the script
  downloads its own copy. Keep both files out of the project: it is public.
- From GitHub: set the four `APPLE_` secrets, then run the *App Store Connect*
  workflow.

**Google Play.** Create the app with the package `com.chandanbsd.kempunela` and
upload `…-google-play.aab` from a release that was signed with your own key.

**Mac App Store.** Export the *macOS* preset, then run `tools/release/mac_store.sh
<exported.zip> <folder>`. Without the `APPLE_` values it only makes an Xcode
archive. With them it signs the archive and sends it, which the first time makes a
Mac installer certificate and a store profile in the Apple account. *1.0.0 was
sent this way on 26 December 2026.*

**Microsoft Store, Flathub.** Not set up yet.

## Building on your own computer

`python3 tools/make_presets.py` writes the build settings. Then, for example:

```bash
godot --rendering-method mobile --path . --export-release Android build/android/ChowkaBara.apk
```

Leave out `--headless` for Android and iOS: without a window Godot cannot
prepare the graphics code, and the first start on a phone becomes slow.

Godot's own files for the iPhone *simulator* do not work on Apple Silicon Macs
(4.8). A real device is fine.

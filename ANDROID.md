# Android version

The game runs on Android phones and tablets (Android 7.0 or newer, 64-bit ARM, which is nearly every phone from
2017 on). It is the same game as the desktop version, fully offline, in landscape.

## Install (sideload)
1. Copy `realmsworn-<version>-android.apk` to the phone or tablet (USB cable, Google Drive, e-mail to
   yourself, or download it straight onto the device).
2. Open the file on the device. Android asks to allow installs from that app (Files, Drive, Chrome, ...): allow it
   for that app, go back and tap Install. Play Protect may warn that the app is from an unknown developer: tap
   "More details" then "Install anyway". From the release after 0.34 the APK is a release build (not debuggable),
   which Play Protect trusts more; see docs/SECURITY_WARNINGS.md for why the warning appears and how to report it.
3. Open "Realmsworn" from the app drawer (called "Path of Champions" before 0.35; the package id com.pathofchampions.offline and the signing key stay the same, so a new build installs over the old one and keeps your saves).

Updating: install a newer APK over the old one. Every build is signed with the same key
(tools/android/debug.keystore), so updates keep your saves. Uninstalling the app deletes its saves.

## Touch controls
- Tap: what a mouse click does (play a card, select an attacker, press a button).
- Long-press (hold about half a second): what hovering does with a mouse. In battle it shows the enlarged card with
  its keyword boxes and details, without playing it. On other screens it shows the details panel and the tooltip.
- Drag a list to scroll it, even when the drag starts on a button. Drag nodes in the studio graph editors as with a mouse.
- The Android back gesture or button closes a popup or tooltip, otherwise it presses the screen's Back button.
  On the main menu it does nothing (use the Home gesture to leave the game).

## Where things are on the device
- Saves, the custom studio pack, installed packs and their backups live in the app's private storage (`user://`),
  exactly as on Windows.
- Installing a pack: Packs > Browse opens Android's file picker; pick the pack's .json file (for example from
  Downloads), then press Install.
- The card art ships inside the APK. Drop-in art (user://art) cannot be reached on Android without a file manager
  that can open app storage, so custom pictures come through packs instead.

## Build it yourself
The GitHub Actions job "Android build" (.github/workflows/build-android.yml) builds the APK on every pull request
and on main; download it from the run's "android-apk" artifact. Locally:

    tools/android/build_apk.sh build/android/realmsworn-android.apk

needs Godot 4.7.2 with its export templates, JDK 17 and an Android SDK with build-tools and platform-tools (set
in Godot's editor settings: Export > Android). The script stages a copy of the project in build/android_stage (so
the art folder is imported as textures; see tools/android/stage_project.py), imports it and exports the
"Android" preset from export_presets.cfg.

The staging step shrinks pictures for phones (cards 240 px wide, relics 256, items 288, powers 176; Pillow writes PNGs and
Godot imports them as lossy textures at quality 0.65, keyword icons lossless; pack images become lossy with a 640 px
limit), which needs Pillow (`pip install pillow`). The game finds imported pictures with ResourceLoader
(ArtFolder.is_imported). 0.31 packed them as plain "keep" files instead and a real phone showed no art at all. Pass `--full-art` to
stage_project.py to keep the full pictures.

No Android SDK (the cloud build environment cannot reach dl.google.com)? `tools/android/make_mini_sdk.sh <dir>` makes
a tiny stand-in: an apksigner built on apksig 2.3.0 from Maven Central (v2 signing only, fine for minSdk 24) and a
stub adb. Point export/android/android_sdk_path at `<dir>` and build as above; any JDK 17+ works. Release 0.31 was
built this way. Prefer a real SDK (or the CI artifact) when you have one.

## Signing
build_apk.sh exports a release APK (APK_MODE=debug for a debuggable one) signed with the committed key
(tools/android/debug.keystore, alias androiddebugkey, password android; also used as the release keystore unless
GODOT_ANDROID_KEYSTORE_RELEASE_* name another). It is committed on purpose so that every build installs over the
last one. Changing it breaks updates over old installs unless it is done with v3 key rotation: read
docs/SECURITY_WARNINGS.md and ask Thomas first. It is fine for sideloading; a Play Store
release would need a private release key, which must never be committed.

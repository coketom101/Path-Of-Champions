# "Virus" and "unsafe app" warnings on Windows and Android

The game is safe, but both platforms warn about programs that come from a developer they do not know yet. This page
says why, what the builds already do about it, and what is left (most of which needs an account in Thomas's name).
Researched 2026-12-05; prices and rules change, so check the linked pages before paying for anything.

## What each warning means

| Where | Warning | Cause | What removes it |
|---|---|---|---|
| Windows, browser | "not commonly downloaded" / "may be dangerous" (Edge, Chrome) | New file, unsigned exe inside | Download reputation, a signature, or the Microsoft Store |
| Windows, on start | "Windows protected your PC" (SmartScreen) | The exe is not code-signed and has no reputation; every new build starts from zero | Code signing plus reputation, or the Microsoft Store |
| Windows, on start | Smart App Control blocks the app (fresh Windows 11 installs) | Unsigned app | Code signing or the Microsoft Store |
| Windows, Defender | "Threat found: Trojan:..." (a real detection) | False positive from Defender's heuristics | Report it to Microsoft (below); our CI scan catches it before release |
| Android | "Play Protect doesn't recognise this developer" / "Unsafe app blocked" | Sideloaded app, unknown signing key; until 0.34 the APK was also a debuggable debug build | Release builds (done), Play Protect appeal, and from 2027 registering the app with Google |

## Already done in the build (free)

- **Android release builds.** tools/android/build_apk.sh exports a release APK (`android:debuggable` is gone; the
  script fails if aapt shows a debuggable release). It is signed with the same key as before
  (tools/android/debug.keystore), so it installs over earlier versions and keeps saves. `APK_MODE=debug` gives the
  old debuggable build. The target SDK is already the newest (36), so Android does not warn "built for an older
  version of Android".
- **Defender scan before every release.** tools/windows/defender_scan.ps1 scans with Microsoft Defender on a
  Windows runner, after updating its signatures. The Build Windows workflow scans the game folder; the Release
  workflow scans the Windows zip (unpacked) and the APK and refuses to publish if Defender flags anything (input
  `allow_flagged=yes` overrides once the false positive is reported). The report is the `defender-report`
  artifact.
- **Checksums and provenance.** Each GitHub Release gets SHA256SUMS.txt and a GitHub build-provenance attestation
  (signed by GitHub, proves the files were built from this repository by release.yml). Check a download with
  `gh attestation verify <file> -R coketom101/Path-Of-Champions`. Attach both to false-positive reports.
- **Exe details.** The Windows exe carries a product name, description, icon and version (from project.godot
  config/version). The rename thread updates the names in export_presets.cfg (`application/company_name`,
  `product_name`, `file_description`) and the Android `package/name`; never change `package/unique_name`
  (com.pathofchampions.offline) or the keystore without reading "Android signing key" below, or updates stop
  installing over old builds.

## Reporting a false positive (free, needs Thomas's own accounts)

- **Microsoft Defender:** https://www.microsoft.com/en-us/wdsi/filesubmission, choose "Software developer", sign in
  with a Microsoft account, upload the flagged file (or the exe from the zip), select "Incorrectly detected as
  malware", and paste the detection name from the defender report. Usually answered in a few days; Microsoft then
  updates the definitions for everyone.
- **Google Play Protect:** the "File a Play Protect appeal" button on
  https://developers.google.com/android/play-protect/warning-dev-guidance (package name
  com.pathofchampions.offline, the APK's SHA-256 from SHA256SUMS.txt).
- **Other antivirus programs** (Avast, Norton, Kaspersky, ...): each has a false-positive form; only needed if a
  player uses one. VirusTotal (virustotal.com) shows which engines flag a file; it cannot be reached from the cloud
  build environment, so check it from a normal browser.

## Options that need an account or money (Thomas decides)

Windows:
1. **Microsoft Store (free). Chosen by Thomas on 2026-12-05; steps in docs/MICROSOFT_STORE.md.** Individual developer accounts cost nothing (ID and selfie check). Store apps are
   MSIX packages that Microsoft re-signs, so they install with no SmartScreen or virus warning and update by
   themselves. Needs: an MSIX package built in CI (makeappx on a windows runner), Store listing text, an age rating
   questionnaire, and the new game name (a name close to "Path of Champions" would likely be refused).
2. **Certum Open Source Code Signing certificate (about EUR 49-69 the first year, then renewal).** A certificate in
   Thomas's name for the zip download. The repository would need an open-source licence. SmartScreen still warns
   until enough people run each signed build (since 2024 even EV certificates no longer skip that).
3. **Azure Artifact Signing ($9.99 a month):** individuals must live in the US or Canada, so not available to
   Thomas as an individual.
4. **SignPath Foundation (free for open source):** needs an OSI licence on everything, a publicly used project and
   SignPath named as publisher; small new projects are often turned down.

Android:
- **Developer verification (Google, 2027 in the UK).** Sideloaded apps from unregistered developers will need the
  "advanced flow" (developer mode, a one-day wait, then a warning on each install). A free limited distribution
  account (no ID, up to 50 devices) or a $25 full account registers the package and signing key so installs stay
  normal.
- **Android signing key.** The current key is committed to this public repository, so anyone could sign an APK
  with it. Before registering with Google, move to a private key kept as a GitHub secret, using APK Signature
  Scheme v3 key rotation (apksigner rotate + lineage) so phones on Android 9+ still accept the update over the old
  install. Do not change the key without Thomas's yes.

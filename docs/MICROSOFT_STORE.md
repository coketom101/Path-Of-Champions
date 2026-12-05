# Releasing on the Microsoft Store

Thomas chose the Microsoft Store (2026-12-05) to stop the Windows "unknown publisher" / SmartScreen warnings:
the Store re-signs the package with Microsoft's certificate, so it installs with no warning and updates itself.
The GitHub zip stays available for anyone who prefers it.

## One-time setup (Thomas)
1. Sign up as an **individual** developer at https://storedeveloper.microsoft.com/ (free; identity check with a
   photo ID and a selfie).
2. In Partner Center, create a new app and **reserve the name** (Realmsworn).
3. Open the app > Product management > **Product identity** and copy three values into
   tools/windows/msix/store_identity.json (or send them to a thread to do it):
   - `Package/Identity/Name` -> `identity_name` (looks like `12345Thomas.Realmsworn`)
   - `Package/Identity/Publisher` -> `publisher` (looks like `CN=1A2B3C4D-...`)
   - `Package/Properties/PublisherDisplayName` -> `publisher_display_name`
   These are not secrets; they are printed in every Store package.
   Done 2026-12-05: Realmsworn, publisher "Last Bit Of Cola Productions", Store ID 9NDJ8Z3NR4TS.

## Each release
1. The Release workflow (release.yml) builds the Windows zip as before, plus a job "Microsoft Store package" that
   packs `<Game>-<version>-store.msix`, installs a test-signed copy on a Windows runner and runs the game's smoke
   test from the installed package. Download the `store-msix-<version>` artifact from that workflow run (Actions
   tab, needs a PC browser signed in to GitHub).
2. Partner Center > the app > Start/Update submission:
   - Packages: unzip the downloaded artifact first (Right-click > Extract All; dragging a file straight out of the
     zip uploads nothing and Partner Center shows "null Bytes / Paused"), then upload the `-store.msix` (398.7 MB for 1.34;
     it uploaded fine on 2026-12-05).
   - Pricing: Free. Properties: category Games > Card & board; no data collected (the game is offline).
   - Age ratings: fill in the IARC questionnaire (fantasy violence, no online interaction, no purchases).
   - Store listing: description, at least one 1366x768 or larger screenshot (tools/screenshot.gd makes them),
     a 300x300 logo is optional. Store artwork (1:1 box art 1080/2160, 2:3 poster 720x1080/1440x2160, 300x300
     logo, emblem and wordmark) is made by `python tools/art/logo/make_logo.py --store <dir>`; the current set is in
     the project files at store/logo/.
   - Submit. Certification usually takes 1-3 days. Updates go through the same steps with a higher version.
3. Partner Center warns that the restricted capability runFullTrust needs approval: expected for every packaged
   desktop app. Under Submission options > Restricted capabilities, give the reason, e.g. "Realmsworn is a Win32
   desktop game built with the Godot engine and packaged as MSIX. runFullTrust is needed to run the game's own
   executable. The game is fully offline, needs no account, and only reads its own install folder and writes its
   saves to the user's app data folder."

## How the package is made
- tools/windows/msix/make_msix_layout.py (tested by tests/test_msix_layout.py) copies the built game folder (exe,
  pck, art/) and writes AppxManifest.xml from AppxManifest.template.xml plus the tile logos from the logo emblem (assets/logo/emblem_512.png; emblem_small_128.png for the 44/50 px tiles).
- Version: the Store needs four numbers, the first not 0 and the last 0, so game version a.b[.c] becomes
  (a+1).b.c.0: 0.34 -> 1.34.0.0. Every new release must be higher than the last one submitted.
- tools/windows/msix/build_msix.ps1 runs makeappx (Windows SDK), signs a test copy with a throwaway certificate and,
  with -TestInstall, installs it, runs `<Game>.exe --headless --log-file ... -- --smoke-test` through its app
  execution alias and uninstalls it. The Build Windows workflow does this on every pull request that touches the
  Windows build.
- The Build Windows workflow (on demand from the Actions tab, or on a pull request that touches the Windows build)
  also uploads the Store package as its `store-msix` artifact, for a Store upload between releases.
- Until store_identity.json is filled in, only the test package is built (identity Realmsworn.Test,
  CN=RealmswornTest), which the Store would refuse.

## Saves
Packaged apps see the normal %APPDATA% folder but write new files to a private per-app copy, so the Store version
can read saves made by the zip version and then keeps its own. Uninstalling the Store app removes its copy.

# Crest

**Know what's next. Study steadily. See what it did.**

A calm macOS menu bar app (plus a main window) for students. By **Blankfold**: small, polished, privacy-first, local-only.

- Exams per subject, with a countdown to the next one in the menu bar
- A study timer that assigns itself to the next exam
- Grades after each exam, and an honest look at whether study time went along with better results
- Abitur Baden-Württemberg (Gymnasium, Abitur 2028): course selection, projection and pass checks. **Unofficial calculation. Your school's result is binding.**
- English and German
- No network access, no analytics, no accounts. Everything stays on your Mac.

Requires macOS 14 Sonoma or later. Universal (Apple silicon + Intel).

## Download and install

> **Crest is not notarized by Apple.** The release build has only an ad-hoc signature (no Apple Developer ID), so Apple has not checked it for malware and macOS cannot confirm who built it. macOS will block it the first time you open it. If you are not comfortable allowing that, [build it from source](#build-from-source) instead.

### 1. Download

Get `Crest-<version>.dmg` and `Crest-<version>.dmg.sha256` from this repository's [Releases page](https://github.com/Blankfold/crest/releases).

### 2. Verify the SHA-256

With both files in your Downloads folder, run this in Terminal:

```bash
cd ~/Downloads && shasum -a 256 -c Crest-*.dmg.sha256
```

It must print `Crest-<version>.dmg: OK`. If it does not, delete the download and do not open it. A matching checksum shows the file arrived exactly as published. It is not a substitute for notarization.

### 3. Install

Open the DMG, drag **Crest** onto the **Applications** shortcut, then eject the DMG. Run Crest from Applications, not from the DMG.

### 4. Allow it to open

1. Open Crest from Applications. macOS warns that it could not verify the app. Click **Done** (not *Move to Trash*).
2. Choose Apple menu > **System Settings** > **Privacy & Security**, then scroll down to **Security**.
3. Next to the message about Crest, click **Open Anyway**. The button is there for about an hour after step 1; if it is gone, open Crest again.
4. Confirm in the dialog that appears and enter your login password if asked.

On first launch Crest opens a short setup; after that it lives in the menu bar. You only need to allow it once per downloaded version. On a Mac managed by your company or school, this option may be unavailable.

See Apple's [Open a Mac app from an unknown developer](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac).

### Updating

Crest never checks for updates by itself, because it never uses the network. **Check for Updates…** in Settings › About only opens the [latest release](https://github.com/blankfold/crest/releases/latest) in your browser. To update, quit Crest, replace the app in Applications and allow it again as above. Your data stays. Afterwards, check that **Launch at login** is still on.

## Your data

Everything stays in the app's sandbox container, `~/Library/Containers/app.blankfold.steady/`, with automatic backups. Crest was called Steady during development; the bundle ID, this folder, the file names in it (`steady.json`) and the `.steady.json` ending of exports keep the old name, so existing data carries over. If you still have a `Steady.app`, quit it and move it to the Trash before using Crest. Settings › Data exports, imports, restores and erases it.

To uninstall, turn off **Launch at login**, quit Crest and move it to the Trash. To remove your data too, use Settings › Data › Erase All Data first.

## Privacy

The app is sandboxed without a network entitlement, so macOS itself blocks connections. `Scripts/privacy-audit.sh` also fails on any network API, in the source and in the built app. Nothing leaves your Mac; exports go only where you save them.

## Build from source

You need Xcode with Swift 6 (16 or later) and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). The Xcode project is generated from `project.yml` and is not committed.

```bash
git clone https://github.com/Blankfold/crest.git && cd crest
```

```bash
xcodegen generate && open Crest.xcodeproj
```

Then pick the **Crest** scheme and press ⌘R.

From the command line, build and test:

```bash
xcodegen generate && xcodebuild -project Crest.xcodeproj -scheme Crest -destination 'platform=macOS' -derivedDataPath build test
```

```bash
Scripts/privacy-audit.sh && Scripts/profile-guard.sh && Scripts/test-scripts.sh
```

If `xcodebuild` says the active developer directory is the Command Line Tools, prefix the command with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Making a release

```bash
Scripts/release.sh
```

This does a clean universal Release build, signs it ad-hoc with Hardened Runtime and the sandbox entitlements, checks signature, entitlements, architectures, local paths and the privacy audit, and writes `build/release/Crest-<version>.dmg` plus its `.sha256`. Finder lays out the window, so run it in a logged-in session. The version is `MARKETING_VERSION` in `project.yml`.

Before publishing, do the network check: run the release build for a session with Little Snitch, LuLu or `nettop -p <pid>` and put "no connections" in the release notes.

Icons and the DMG background come from `Design/*.svg`; after changing them run `Scripts/make-icons.sh` (needs `brew install librsvg`).

The source folders and modules (`Steady/`, `SteadyCore`, `SteadyTests`) also keep the old name.

See [PLAN.md](PLAN.md) for decisions, rules and how distribution changes with an Apple Developer account (section 10).

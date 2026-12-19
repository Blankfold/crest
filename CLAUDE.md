# Crest — project rules

Crest is a macOS menu bar app plus main window (Blankfold label) for students: exams per subject with countdowns, a study timer that auto-assigns to the next exam, grades after each exam, and an honest view of whether study time went along with better results. Grading is defined by pluggable profiles; v1 ships Abitur Baden-Württemberg (Abitur 2028 rules). Small, calm, local-only.

The product was renamed from Steady to Crest (PLAN D-01). Internal names stay: folders `Steady/`, targets `SteadyCore` and `SteadyTests`, bundle ID `app.blankfold.steady`, data folder `Application Support/Steady`, `steady.json`, `.steady.json` exports. Never change the ones that locate user data without a migration.

**PLAN.md is the source of truth**: decisions D-xx, Abitur rules R-xx, [Verify] items V-xx, milestones M0–M12. Read the relevant sections before starting a milestone. If code and plan disagree, ask. Never guess an Abitur rule: if something isn't in §6, stop and ask.

## Stack
- Swift 6 (language mode 6, strict concurrency `complete`), SwiftUI + Observation, Swift Charts, macOS 14+, universal (arm64 + x86_64).
- XcodeGen: edit `project.yml`, never the `.xcodeproj` (gitignored). Run `xcodegen generate` after adding/removing files.
- Targets: `SteadyCore` (static lib: models, profiles, calculations, statistics, persistence; no SwiftUI/AppKit), `Crest` (app, sources in `Steady/`: views, view models, menu bar, notifications, login item), `SteadyTests` (Swift Testing, links SteadyCore, no host app).
- `LSUIElement = YES`; our own `NSStatusItem` with a popover (`Steady/MenuBar/`; not `MenuBarExtra`, which ignores right clicks) + a `Window` scene; Dock icon only while the main window or onboarding is open. The never-inserted `MenuBarExtra` in `SteadyApp` stops SwiftUI opening a window at launch: keep it first.
- Bundle ID `app.blankfold.steady`. Signing "Sign to Run Locally" (`CODE_SIGN_IDENTITY = -`). App Sandbox ON, Hardened Runtime ON.

## Commands
- Generate: `xcodegen generate`
- Build + test: `xcodebuild -project Crest.xcodeproj -scheme Crest -destination 'platform=macOS' -derivedDataPath build test`
- Privacy audit: `Scripts/privacy-audit.sh` (must pass before every commit from M0)
- Profile guard: `Scripts/profile-guard.sh` (must pass from M2)
- Script self-test: `Scripts/test-scripts.sh` (run after changing either script)
- Release-binary audit: `Scripts/privacy-audit.sh --binary <path to Crest.app>`
- If `xcodebuild` complains about the developer dir, prefix with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Hard rules
- **No network, ever.** No URLSession/URLRequest/Network/WKWebView/sockets, no http(s) literals except the releases page `https://github.com/blankfold/crest/releases/latest` opened via `NSWorkspace` ("Check for Updates…"). No analytics, crash reporters, update checks, accounts, iCloud. No network entitlements.
- **No third-party dependencies** (SPM, CocoaPods, vendored code). Apple frameworks only.
- **Core is grading-system-agnostic.** Nothing outside `SteadyCore/Profiles/<Name>/`, `SteadyTests/Profiles/<Name>/`, `Steady/Profiles/<Name>/` and the two registries may mention a specific profile, its terms (Leistungsfach, Abitur, Block I…) or its catalog keys. Adding a profile must stay a self-contained change (PLAN §5.4).
- **Exact math for official results.** Use `Rational` and named rounding functions (`roundHalfUp`). No `Double` in any official calculation; `Double` only for display estimates and Insights statistics.
- Every [Verify] rule is a named constant/function in `Profiles/AbiturBW/Rules.swift` with a doc comment pointing to PLAN §6.4. Changing one means updating PLAN §6.4 and its test in the same change.
- Estimates and projections must never look official: use the D-43 markers.
- No gamification: no streaks, badges, confetti, goals, guilt or nagging notifications. One accent color (orange, see D-41), used as fill/stroke, never as body text.
- No grades, subject names or study data in logs.
- Never write the data file non-atomically; never silently replace user data (back up before import, quarantine corrupt files).

## Workflow
- One milestone at a time; meet its "done when" and test plan before the next. Do not build ahead.
- Before finishing: `xcodegen generate`, build, all tests green, no new warnings, privacy audit (and profile guard from M2). Update the milestone's "As built" note in PLAN.md.
- Time-dependent code takes the `Clock` protocol; tests use a fake clock and fixed time zones.
- All user-facing strings in `Localizable.xcstrings` (en + de). German formatting (decimal comma) via formatters, never string concatenation.
- Accessibility in every UI change: VoiceOver labels, keyboard access, Increase Contrast, Reduce Motion.
- Small commits on `main`; commit only when asked. `main` must always build.
- Don't touch signing certificates or Apple accounts.

## Reference
- Sibling apps for conventions: `../hush` (macOS menu bar, release script, README install steps, `SMAppService` login item), `../photo-cleaner` (Prune: PLAN/decision style, privacy audit script).
- Abitur sources: Leitfaden Abitur 2028 (KM BW, 16.12.2025) and AGVO (GBl. 2018 Nr. 17, since amended). See PLAN §6.1.

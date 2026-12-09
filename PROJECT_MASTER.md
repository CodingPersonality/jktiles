# PROJECT_MASTER.md — Technical Specification + Live Tracking File

> **MANDATORY FOR ALL AI MODELS:** Read this entire file before doing any work. Update **Part B** of this file immediately after any work — including minor edits — before ending your session. Do not skip this step.

**Project:** JKtiles
**Stack:** Flutter + Dart (Android + iOS)
**Owner constraint:** No iPhone/Mac available — iOS cannot be manually tested. See Part A, Section 4.

**Document type:** Project Specification & AI Collaboration Protocol
**Status:** Draft v1.0 — Phase 2/3 Complete (Verified on Physical Android + Cloud macOS iOS CI)
**Last updated:** 2026-12-09

> **How this file is organized:** This file combines what was previously two separate files — `TECHNICAL_SPEC.md` and `PROJECT_STATE.md`.
> - **Part A — Technical Specification** is the stable reference (formerly `TECHNICAL_SPEC.md`). It rarely changes once the foundation is set.
> - **Part B — Live Tracking** is the operational, constantly updated state of the project (formerly `PROJECT_STATE.md`).
> - Wherever the original files referred to "both files", `TECHNICAL_SPEC.md`, or `PROJECT_STATE.md`, those references now point to this single file and its Part A / Part B.

---

## 0. Quick Orientation (read first)

- **Current phase:** Terra Atelier Design + Calculator Pro + Quote Pro Inquiry Implemented — Live Firebase (`jktiles-app-2026`), Physical Android Verified (`SM M526B`), and GitHub Actions CI (`Android` & `macOS iOS`)
- **Current blocking priority (P0):** _None — `flutter analyze` (`0` issues), `21/21` automated tests, release APK (`59.6 MB`), and live `SM M526B` launch (`PID 16420`) all passed._
- **Last session summary:** Diagnosed and fixed the PDF rendering glitch shown in the Owner's screenshot where `borderRadius: 999` on the Phone capsule caused `package:pdf`'s Bezier corner arcs to overshoot across the page (`#F0DCCD` diagonal fill hiding the header and `CUSTOMER NAME` box). Replaced with safe bounded radii (`<= 9pt`), added `PageTheme.buildBackground` painting the full-bleed warm stone `#F3ECE4` page frame + `#FFFFFF` outer sheet + 3-segment Espresso/Sandstone top accent bar, and aligned the Bank Account and Grand Total bottom panels to matching `164pt` height. Verified all 319 Bezier curves within bounds, `flutter analyze` (`0` issues), `21/21` tests passing, `app-release.apk` (`59.6 MB`), and live launch on `SM M526B` (`PID 16420`, `WaitTime: 3115 ms`, 0 errors).
- **Safe to assume:** Live Firebase Auth (`3` test users), Cloud Firestore (`tiles`, `dealer_prices`, `users`, `favorites`, `inquiries`), Security Rules, and R8-verified Android release APK are all live and working.

---
---

# PART A — TECHNICAL SPECIFICATION (Stable Reference)

## 1. Objective

Build a production-quality Android and iOS mobile application from scratch using Flutter + Dart. Development is led by a non-technical owner ("the Owner") with no prior coding, Android, or iOS experience, using a "vibe coding" workflow where multiple AI models write and modify code based on natural-language direction. Development must proceed in a controlled, trackable, and reproducible way so that **any** AI model, at **any** point in the project's life, can pick up work with full context.

## 2. Project Roles

| Role | Description |
|---|---|
| **Owner** | Provides direction, priorities, and approvals. No coding knowledge. Cannot test on iOS/Mac hardware. |
| **AI Model (any)** | ChatGPT, Codex, Gemini, Claude, Kimi, Groq, Qwen, or any other model used in session. Writes/modifies code, and is **required** to read and update the tracking system (Section 5) before and after every work session. |
| **Editor** | Android Studio and Antigravity (AI-native code editor), used as the primary interface for vibe coding. |

## 3. Tools & Tech Stack

| Layer | Choice | Notes |
|---|---|---|
| Framework | **Flutter** (stable channel) | Single codebase for Android + iOS |
| Language | **Dart** (null-safety enabled) | Latest stable SDK compatible with pinned Flutter version |
| Editor | **Antigravity and Android Studio** | AI-assisted IDE used by the Owner |
| AI Models | ChatGPT, Codex, Gemini, Claude, Kimi, Groq, Qwen, etc. | Interchangeable; must all follow this spec and the tracking protocol |
| State Management | To be fixed in Architecture Decision Log (e.g., Riverpod or Bloc) — chosen for stability, strong community support, and testability | Must not be changed casually once fixed *(Resolved in Part B: `flutter_riverpod`)* |
| Linting | `flutter_lints` (latest stable) | Enforced via `analysis_options.yaml` |
| Dependency hygiene | All packages pinned to latest **stable** (non-pre-release) versions at time of use | Re-checked periodically for security updates |
| Version Control | Git (recommended, even if local-only) | Enables rollback and change review |

## 4. Platform Compatibility Strategy (Android + iOS, iOS Untestable Locally)

The Owner has no iPhone, Apple device, or Mac, and **cannot manually test iOS builds**. This is a hard constraint that drives every technical decision. The project must therefore default to the **safest, most portable choice** at every step:

- Prefer Flutter's own cross-platform widgets (Material + Cupertino adaptive patterns) over platform-specific native code.
- Avoid or minimize use of native plugins that require manual iOS-side configuration (e.g., custom Xcode build steps, CocoaPods native code) unless no reliable pure-Dart/Flutter alternative exists.
- Any plugin added must be verified (by documentation, changelog, and community adoption) to have **active iOS support**, not just "theoretically supports iOS."
- Avoid device-specific assumptions (notches, aspect ratios, safe areas) — always use `SafeArea`, `MediaQuery`, and layout builders rather than hardcoded dimensions.
- No feature should be shipped that is known to behave differently or unpredictably between platforms without an explicit platform-check and fallback (`Platform.isIOS` / `Platform.isAndroid` or `Theme.of(context).platform`).
- Where iOS-specific testing would normally be required, the AI model must flag this explicitly in the tracking section (Part B) as an **"Unverified on iOS — requires manual check"** item, rather than silently assuming correctness.
- CI-based iOS builds/emulation (e.g., a cloud build service) should be considered later as a substitute for physical device testing — to be logged as a future task, not assumed to exist yet.

## 5. Tracking System (Mandatory for All AI Models)

This file is the single source of truth for project state. It has two parts: the stable reference (Part A) and the live tracking (Part B). **Every AI model must read this entire file before starting any work, and update it (Part B) after any work** (code, config, planning, or discussion) — no exceptions, regardless of how small the change is.

*(In the original setup these were two separate documents. Their roles are preserved below.)*

### 5.1 Part B — Live Tracking (formerly `PROJECT_STATE.md`)
The operational tracking section. Contains:
- Current snapshot of the app
- Completed / in-progress / backlog task lists
- Priorities (what is urgent right now)
- Detailed, timestamped change log (including minor edits)
- Known risks, especially iOS-unverified items
- Decisions log (why something was chosen, so it isn't re-litigated or silently reversed)

### 5.2 Part A — Technical Specification (formerly `TECHNICAL_SPEC.md`)
The stable reference. Rarely changes once the foundation is set. Defines scope, stack, constraints, and non-negotiable rules. If an AI model believes Part A must change, it must log the proposed change and reasoning in Part B under "Decisions Log" before editing Part A.

### 5.3 Mandatory AI Workflow
Every AI model, in every working session, must:
1. **Read** this entire file (Part A and Part B) in full before writing or modifying any code.
2. **Analyze** what is in progress, what is next priority, and what constraints apply (especially platform-compatibility rules).
3. **Execute** the requested work within those constraints.
4. **Update** Part B immediately afterward — moving tasks between Completed/In Progress/Backlog, logging every change (even minor ones) with a timestamp and short description, and noting any new risks or unverified-on-iOS items.
5. **Never** silently skip this cycle, even for "small" or "quick" changes.

## 6. Functional Requirements (Foundation Phase)

- A fresh Flutter project, no legacy/inherited code.
- Clean, modular folder structure (see Section 8) that scales as features are added.
- A minimal but working app shell (navigable base screen(s)) to prove the build pipeline works end-to-end on both platforms.
- No feature-specific business logic yet — this phase is strictly the professional, secure, robust base.

## 7. Non-Functional Requirements

| Category | Requirement |
|---|---|
| **Security** | No hardcoded secrets/keys; use secure storage patterns from the start; dependencies kept current to avoid known CVEs. |
| **Robustness** | Centralized error handling; no unhandled exceptions; defensive coding on all async/network paths. |
| **Up-to-date tooling** | Flutter SDK, Dart SDK, and all packages on latest **stable** releases at time of setup; documented versions in Part B of this file. |
| **Responsiveness** | UI must adapt correctly across phone sizes, tablets, aspect ratios, and both platforms' safe areas/notches, using responsive layout techniques (not fixed pixel values). |
| **Maintainability** | Code organized so any AI model (not just the one that wrote it) can understand and extend it, aided by comments and the tracking file. |
| **Reproducibility** | Anyone following this file (Part B + Part A) should be able to reconstruct the current state of the app from scratch if needed. |

## 8. Initial Project Structure

```
flutter_app/
├── lib/
│   ├── main.dart
│   ├── core/
│   │   ├── config/        # environment/config values
│   │   ├── constants/     # app-wide constants
│   │   ├── theme/         # colors, typography, responsive theme
│   │   ├── utils/         # helpers, extensions
│   │   ├── errors/        # error/failure handling
│   │   └── network/       # future API/client setup
│   ├── routes/            # app routing/navigation
│   ├── shared/
│   │   ├── widgets/       # reusable UI components
│   │   └── models/        # shared data models
│   └── features/          # one folder per feature, added later
├── test/                  # unit/widget tests
├── assets/
│   ├── images/
│   └── fonts/
├── pubspec.yaml
├── analysis_options.yaml
└── docs/
    ├── TECHNICAL_SPEC.md   # (originally planned location; now merged into PROJECT_MASTER.md)
    └── PROJECT_STATE.md    # (originally planned location; now merged into PROJECT_MASTER.md)
```

## 9. Priority Rules for Task Management

Tasks in Part B must be tagged with one of:
- **P0 — Blocking:** must be done now; nothing else should proceed until resolved.
- **P1 — High:** needed for current phase to be considered complete.
- **P2 — Normal:** planned work, not urgent.
- **P3 — Later:** backlog, future enhancement.

Any AI model picking up work should default to the highest-priority open item unless the Owner explicitly directs otherwise.

## 10. Change Management Rule

No architectural decision (state management choice, folder structure, core dependency) may be silently changed by a later AI model. Any such change must be:
1. Logged as a proposal in Part B under Decisions Log,
2. Clearly justified,
3. Applied only after being recorded — not reversed or re-decided invisibly in a later session.

*End of Part A. Part A is the stable reference. For live status, see Part B below.*

---
---

# PART B — LIVE TRACKING (Updated Every Session)

## 1. Completed ✅

| Date | Item | Notes |
|---|---|---|
| 2026-12-06 | `TECHNICAL_SPEC.md` drafted | Defines stack, platform strategy, tracking rules |
| 2026-12-06 | `PROJECT_STATE.md` created | Initial template, no app code yet |
| 2026-12-06 | Initial folder skeleton drafted | See `flutter_project_skeleton` — not yet a real `flutter create` project |
| 2026-12-06 | `TECHNICAL_SPEC.md` and `PROJECT_STATE.md` merged into this single file (`PROJECT_MASTER.md`) | Content preserved; see Change Log |
| 2026-12-06 | Flutter & Dart SDK installed and pinned | Flutter `3.50.2` (stable, rev `7ba05ddf9b`), Dart `3.14.2`, DevTools `2.61.0` at `C:\Users\Patel\develop\flutter` (added to User `PATH`) |
| 2026-12-06 | Fresh Flutter project created (`flutter create`) | Replaced empty native Kotlin template with `jktiles` (`org: com.jktiles`, platforms: `android,ios`) |
| 2026-12-06 | Linting & dependencies configured | `analysis_options.yaml` (`flutter_lints ^6.0.0`, `prefer_single_quotes`, `avoid_print`); `flutter_riverpod ^3.5.0`, `go_router ^18.1.5`, `material_ui ^1.1.0`, `cupertino_icons ^1.0.8` |
| 2026-12-06 | Modular folder structure & core scaffolding created | `core/config`, `core/constants`, `core/theme` (+ `responsive.dart`), `core/utils`, `core/errors`, `core/network`, `routes/`, `shared/`, `features/home/`, `assets/` |
| 2026-12-06 | Minimal 2-screen responsive app shell built | `HomeScreen` and `StatusScreen` with `GoRouter`, `ProviderScope`, `SafeArea`, `ResponsiveContainer`, and `ErrorHandler` |
| 2026-12-06 | Static analysis, widget tests, and Android debug build verified | `flutter analyze` (0 issues), `flutter test` (2/2 tests passed), `flutter build apk --debug` built `build\app\outputs\flutter-apk\app-debug.apk` |
| 2026-12-06 | `PROJECT_MASTER.md` saved in repo root and Git initialized | Version control enabled for safe rollback |
| 2026-12-06 | Android `cmdline-tools;latest` installed & SDK licenses accepted | Installed to `%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest`; `flutter doctor` Android toolchain now `[√]` |
| 2026-12-06 | Live Android device run verified (`SM M526B`, Android 13) | Installed & launched `app-debug.apk` (`com.jktiles.jktiles/.MainActivity`, `PID 30237`, Impeller OpenGLES initialized, 0 errors in `logcat`) |
| 2026-12-06 | Foundation test suite expanded (`6/6` passing) | Added `test/core_foundation_test.dart`; `flutter analyze` (0 issues) and `flutter test` (6/6 passed) |
| 2026-12-07 | Luxury Stone & Gold theme applied | Deep Charcoal `#121215`, Stone `#1B1C20`, Warm Gold `#D4AF37`, plus optional Warm Ivory light mode (`core/theme/`) |
| 2026-12-07 | Phase 2 Tile Catalog & Search built | `TileProduct`, `TileCatalogRepository` (10 sample SKUs), `CatalogScreen` (search, room/finish/size/stock filters, responsive 1–3 col layout), `TileDetailScreen`, and procedural `TileSwatchPreview` |
| 2026-12-07 | Phase 2 Tile Area & Box Calculator built | `TileCalculatorService` (feet/meters, room L×W or direct area, wastage %, customer/dealer pricing) & `CalculatorScreen` |
| 2026-12-07 | Phase 2 Customer/Dealer Inquiry & Auth-ready Account built | `InquiryScreen` (box steppers, clipboard quote copy, local history) & `AccountScreen` (`UserRole.customer` / `UserRole.dealer`, preview auth repository ready for Firebase) |
| 2026-12-07 | Responsive 4-tab `AppShell` wired via `GoRouter` | `NavigationBar` (phones) / `NavigationRail` (wide screens) across Catalog, Calculator, Inquiry (with badge), and Account |
| 2026-12-07 | Phase 2 tests, APK build & live phone launch verified | `flutter analyze` (0 issues), `flutter test` (`9/9` passed), `flutter build apk --debug` (`47.6s`), installed & cold-launched on `SM M526B` (`PID 8151`, 0 errors) |
| 2026-12-07 | Firebase project & apps provisioned (`jktiles-app-2026`) | Created project via Firebase CLI; registered Android (`1:906604867456:android:4785412e28504c061f9b65`) & iOS (`1:906604867456:ios:dad8542c5562993d1f9b65`) apps; downloaded `google-services.json` & `GoogleService-Info.plist`; created `lib/firebase_options.dart` |
| 2026-12-07 | FlutterFire SDKs & live repositories integrated | Added `firebase_core ^5.2.0`, `firebase_auth ^7.1.0`, `cloud_firestore ^7.2.0`; configured `com.google.gms.google-services` (`4.4.2`); built `FirebaseAuthRepository`, `FirestoreTileCatalogRepository`, `FirestoreInquiryRepository` |
| 2026-12-07 | Cloud Firestore database, security rules & Auth deployed | `firestore.rules` authored via `firestore-rules-author`; deployed `(default)` Firestore database, rules, indexes, and `emailPassword` + `anonymous` Auth providers to `jktiles-app-2026` |
| 2026-12-07 | Firebase-connected Android build & live phone run verified | Added `kotlin.incremental=false` in `android/gradle.properties`; `flutter analyze` (0 issues), `flutter test` (`9/9` passed), `flutter build apk --debug` (`231.8s`), cold-launched on `SM M526B` (`PID 27474`, 0 errors) |
| 2026-12-07 | Saved Favorites / Wishlist with Firestore sync built | Added `FavoritesRepository` (`users/{uid}/favorites/{tileId}`), `FavoritesNotifier`, heart toggles on `CatalogScreen` & `TileDetailScreen`, `Favorites` filter chip, and owner-only rules deployed |
| 2026-12-07 | Quote Preview & Dealer CSV Export built | Added `QuoteFormatter` (`formatTextSummary`, `formatCsv`) and Quote Export bottom sheet in `InquiryScreen` |
| 2026-12-07 | GitHub Actions CI workflow added (Android + iOS macOS check) | Added `.github/workflows/ci.yml` (`analyze_and_test`, `build_android`, and `macos-latest` `flutter build ios --no-codesign`) |
| 2026-12-07 | Tests (`11/11`), rules deploy & phone launch verified | `flutter analyze` (0 issues), `flutter test` (`11/11` passed), `firebase deploy --only firestore:rules`, `flutter build apk --debug` (`105.3s`), launched on `SM M526B` (`PID 4934`, 0 errors) |
| 2026-12-07 | Branded JKtiles logo & Android/iOS launcher icons added | Generated `assets/images/jktiles_logo.jpg`, updated `pubspec.yaml`, added `JKtilesLogo` widget, and generated all 5 Android `mipmap-*` & 15 iOS `AppIcon` PNGs |
| 2026-12-07 | Calculator room presets & Inquiry receipt modal added | Added 1-tap room presets in `CalculatorScreen` + clickable inquiry receipts in `InquiryScreen` |
| 2026-12-07 | Firestore catalog seed script created & tests (`12/12`) verified | Added `tool/seed_firestore.mjs`, verified `flutter analyze` (0 issues), `flutter test` (`12/12` passed), `flutter build apk --debug` (`68.5s`), launched on `SM M526B` (`PID 11157`, 0 errors) |
| 2026-12-07 | Side-by-Side Tile Compare & Inquiry status polish built | Added `CompareTilesNotifier` (up to 3 tiles), `CompareScreen` (`/compare`), compare toggles on Catalog & Detail, and Inquiry `status` chip + timestamp |
| 2026-12-07 | Android Release APK (`--release`) & Gradle RAM tuning verified | Tuned `android/gradle.properties` (`-Xmx2560m`, `workers.max=2`); `flutter analyze` (0 issues), `flutter test` (`13/13` passed), `flutter build apk --release` (`52.0 MB`, `144.9s`), launched on `SM M526B` (`PID 19442`, 0 errors) |
| 2026-12-07 | Live Cloud Firestore catalog seeded (`tiles` & `dealer_prices`) | Converted seed script to `tool/seed_firestore.cjs`, ran against `jktiles-app-2026`, verified `10 tiles` and `10 dealer_prices` documents live in Firestore |
| 2026-12-07 | Admin Catalog Editor & secure `admins/{uid}` rules built | Added `AdminCatalogScreen`, `AdminTileFormScreen`, `FirestoreTileCatalogRepository.saveTile/deleteTile`, `tool/grant_admin.cjs`, updated & deployed `firestore.rules` via `firestore-rules-author` |
| 2026-12-07 | Admin tests (`14/14`), release APK (`52.4 MB`) & phone launch verified | `flutter analyze` (0 issues), `flutter test` (`14/14` passed), `flutter build apk --release` (`78.2s`), launched on `SM M526B` (`PID 31888`, 0 errors) |
| 2026-12-07 | Owner Admin account activated in Firestore | Ran `tool/grant_admin.cjs` for `coding3412@gmail.com` (`uid: qAm0IBYe8dbRqhnj514GXiTJNYU2`) |
| 2026-12-07 | Pushed to GitHub & verified Android + macOS iOS Cloud CI | Remote `https://github.com/CodingPersonality/jktiles`; CI run `#47703913667` passed (`Analyze & Test`, `Android Debug APK`, `iOS Build Check (No Codesign)`) |
| 2026-12-07 | Switched default appearance to Light Mode (`Warm Ivory & Bronze`) | Updated `theme_provider.dart`, aligned `AppTheme.light()`, updated widget test; 14/14 tests & release APK build passed |
| 2026-12-07 | Implemented **Terra Atelier** design system across entire app | Bundled Playfair Display / Raleway / Spline Sans Mono fonts, full light/dark & semantic palettes, `TerraFormat` (`tabular-nums`), flat tonal cards & capsule components, Android/iOS launch screens, `17/17` tests (`390px` responsive check), release APK (`52.6 MB`) verified on `SM M526B` (`PID 18834`) |
| 2026-12-07 | Upgraded Calculator into **Calculator Pro (Multi-Room & Deductions)** | Added multi-room spaces + area deductions (`CalculatorRoom`), live catalog SKU chips, 20-type **Add Room** modal + bottom-sheet picker, `Companion Materials` estimates, `Share Spec` clipboard export; `19/19` tests, release APK (`53.0 MB`), and `SM M526B` launch (`PID 24190`) passed |
| 2026-12-08 | Modernized Inquiry into **Quote Pro — Smart Estimate** | Added `<N> SKUs` header pill, collapsible `Customer Details` (`Edit`/`Done`), `+ Add Tile` searchable catalog picker, `64×64` swatch line-item cards with box steppers, tonal total footer (`Export Quote` + `Submit Inquiry`), and `useRootNavigator: true` modal fix; `20/20` tests, release APK (`52.6 MB`), and `SM M526B` launch (`PID 13928`, `1083 ms`) passed |
| 2026-12-08 | Recreated exact **Quote Pro** Inquiry UI from reference image | Matched header bar, `#FAF6F1` labeled fields, line-item cards (`Remove`, room pill, circular `− / +`, `pcs`), **Discount & Tax** card (`0–15%` Trade Discount, `0–18%` GST), `#F2ECE5` `TOTAL BOXES / GRAND TOTAL` footer (`Share Quote`, `Save as Draft`, `Save Quote`), and `Saved Quotes` (`All`/`Draft`, `Load`/`Share`/`Delete`); `20/20` tests, release APK (`52.8 MB`), and `SM M526B` launch (`PID 18188`, `1809 ms`) passed |
| 2026-12-08 | Added PDF Quote generation & native sharing (`Share Quote`) | Added `pdf ^3.13.1` + `printing ^5.15.1` and `QuotePdfGenerator`; **Share Quote** / **Share** builds A4 Terra Atelier PDFs with Unicode `₹` fonts (`Share PDF` + `Preview / Print PDF` + `Copy CSV`/`Copy Text`); `21/21` tests, release APK (`58.4 MB`), and `SM M526B` launch (`PID 27067`, `1118 ms`) passed |
| 2026-12-08 | Added automated iOS Simulator E2E test & screenshots in CI | Added `integration_test/ios_smoke_test.dart`, `test_driver/integration_test.dart`, and iPhone Simulator `flutter drive` + artifact screenshot upload in `.github/workflows/ci.yml`; `flutter analyze` (`0`) and `21/21` tests passed |
| 2026-12-08 | Upgraded CI actions to Node.js 24 versions | Updated `.github/workflows/ci.yml` to `actions/checkout@v7`, `actions/setup-java@v5`, and `actions/upload-artifact@v7` to eliminate Node.js 20 & `setup-java@v4` deprecation warnings |
| 2026-12-08 | Made Inquiry Phone / WhatsApp field empty by default | Removed `'9876543210'` hint from `_CustomerDetailsCard` in `inquiry_screen.dart`; updated test (`21/21` passing), `app-release.apk` (`58.4 MB`), and `SM M526B` launch (`PID 4974`, `2036 ms`) passed |
| 2026-12-08 | Added free iOS export artifacts (`unsigned .ipa` + Simulator `.app` zip) to CI | Updated `.github/workflows/ci.yml` `build_ios` to package and attach `jktiles-ios-unsigned.ipa` and `jktiles-ios-simulator-app.zip` via `upload-artifact@v7` (`archive: false`) |
| 2026-12-09 | Replaced Quote PDF with **JK Trading Co.** architectural format | Rebuilt `quote_pdf_generator.dart` to A4 Landscape with company details, Date/Day card, Customer/Address strip, 7-col `Materials` table, HDFC Bank details + live UPI QR code (`pw.BarcodeWidget`), CGST/SGST split, and espresso `GRAND TOTAL` bar; `21/21` tests, `app-release.apk` (`59.6 MB`), and `SM M526B` (`PID 5129`, `1682 ms`) passed |
| 2026-12-09 | Fixed Quote PDF corner Bezier bleed & matched framed sheet layout | Replaced `borderRadius: 999` Phone pill arc overshoot and `ClipRRect`/`BorderRadius.only` header clipping with `PageTheme.buildBackground` framed `#FFFFFF` card on `#F3ECE4` canvas, safe `<= 9pt` radii, and aligned `164pt` Bank/Total panels; verified 319/319 curves in-bounds, `21/21` tests, `app-release.apk` (`59.6 MB`), and `SM M526B` (`PID 16420`) |

## 2. In Progress 🔄

| Item | Owner/Model | Status detail |
|---|---|---|
| _(none)_ | — | Phase 2 (including live Firebase Auth & Firestore) is built and running on Android; ready for Owner testing & Firestore catalog seeding |

## 3. Backlog / To-Do (Prioritized)

> Priority key: **P0** blocking · **P1** high (needed to finish this phase) · **P2** normal · **P3** later/backlog

| Priority | Task | Notes |
|---|---|---|
| P2 | Replace starter 10-SKU catalog & procedural swatches with real JKtiles products, photos, and Showroom Contact | Can be added anytime via the in-app **Admin Catalog Editor** or assets |
| P3 | Configure production Android Play Store release signing keystore & Apple Developer signing (before store release) | Android release APK currently uses debug signing config in `android/app/build.gradle.kts` |
| P3 | Run manual visual/runtime check on a physical iPhone or cloud iOS Simulator before App Store submission | iOS **compilation** is verified via macOS CI; live runtime UI check still needs an iOS device/simulator |

## 4. Risks & Unverified Items ⚠️

| Item | Risk | Mitigation |
|---|---|---|
| iOS cannot be physically tested by Owner | Platform-specific bugs may go unnoticed until a real device/tester is available | Favor pure-Flutter/Dart solutions over native plugins; flag every iOS-relevant change here explicitly |
| Multiple AI models will touch this codebase | Risk of inconsistent style, silently reversed decisions, or duplicate effort | This file + mandatory read/update workflow; Decisions Log below is binding |
| `ios/` runner, `Info.plist`, `GoogleService-Info.plist`, Firebase iOS plugins (`firebase_core`, `firebase_auth`, `cloud_firestore`), `printing` PDF share sheet, and adaptive UI | **iOS compilation + headless iPhone Simulator runtime checked via macOS CI (`ios_smoke_test.dart`); physical iPhone hardware/TestFlight interactions (native AirDrop/WhatsApp PDF share extension) still require manual check before App Store release** | Keep all PDF layout pure Dart (`pdf`) + standard UIKit/AirPrint (`printing`) and inspect `ios-simulator-screenshots` artifacts in GitHub Actions |
| `firestore.rules` emulator suite dry-run not run locally | Rules compiled & deployed to Firebase cloud cleanly, but automated rules unit tests via Firebase Emulator were not executed | Test live reads/writes from phone and add Firestore rules emulator tests if needed |

## 5. Decisions Log

> Record every non-trivial technical decision here — what was decided, why, and by which session/model. Do not reverse a logged decision without adding a new entry explaining why.

| Date | Decision | Reasoning | Logged by |
|---|---|---|---|
| 2026-12-06 | Use Flutter + Dart for both platforms | Owner-specified; single codebase; mature cross-platform support | Claude (planning session) |
| 2026-12-06 | Default to pure-Flutter/Dart solutions over native plugins wherever possible | Owner cannot test iOS; minimizes platform-specific breakage risk | Claude (planning session) |
| 2026-12-06 | Merge `TECHNICAL_SPEC.md` and `PROJECT_STATE.md` into one file (`PROJECT_MASTER.md`) with Part A (spec) and Part B (live tracking) | Owner request; one file for AI models to read and update; all original content and rules preserved | Claude (merge session) |
| 2026-12-06 | Replace pre-existing native Android (Kotlin/Compose) studio template with fresh `flutter create` (`jktiles`, org `com.jktiles`, `--platforms=android,ios`) | Existing folder only held Android Studio's default `"Hello Android!"` template with no custom code and no iOS support; replacing it aligns with Part A | Gemini (foundation session) |
| 2026-12-06 | Use **Riverpod** (`flutter_riverpod ^3.5.0`) for state management | Pure Dart/Flutter (no native iOS/Android code), compile-time safe, strong community support, easy to test | Gemini (foundation session) |
| 2026-12-06 | Use **GoRouter** (`go_router ^18.1.5`) for navigation/routing | Official Flutter team package, pure Dart, declarative routes with built-in fallback error screen | Gemini (foundation session) |
| 2026-12-06 | Pin initial toolchain & dependencies: Flutter `3.50.2` (stable), Dart `3.14.2`, `material_ui ^1.1.0` (`1.12.0`), `cupertino_icons ^1.0.8` (`1.0.9`), `flutter_lints ^6.0.0` | Ensures reproducible builds and satisfies Part A version tracking | Gemini (foundation session) |
| 2026-12-06 | Adopt **Luxury Stone & Gold** visual theme (Deep Charcoal `#141416`, Stone `#1E1E22`, Warm Gold `#D4AF37`, Ivory `#F4EFE6`) | Owner-selected brand aesthetic for JKtiles; supports both dark-first luxury mode and warm ivory light mode | Gemini (Phase 2 session) |
| 2026-12-06 | Use feature-first modular architecture (`catalog`, `calculator`, `inquiry`, `auth`) with abstract repository interfaces (`TileCatalogRepository`, `AuthRepository`, `InquiryRepository`) | Lets Owner use and test the full app immediately on Android while keeping Firebase Auth + Cloud Firestore as a clean drop-in swap once Firebase project credentials are linked | Gemini (Phase 2 session) |
| 2026-12-06 | Defer `firebase_core` / `firebase_auth` / `cloud_firestore` package wiring to Phase 2B (after Owner links Firebase project) | Adding Firebase Gradle/CocoaPods plugins without `google-services.json` / `GoogleServiceInfo.plist` / `firebase_options.dart` would break builds; requires Owner Google account sign-in | Gemini (Phase 2 session) |
| 2026-12-07 | Use Cloud Firestore **Standard Edition** `(default)` database on project `jktiles-app-2026` | Spark (free) tier compatible, zero unexpected Enterprise billing, works cleanly with `FirebaseFirestore.instance` | Gemini (Phase 2B session) |
| 2026-12-07 | Separate `dealer_prices/{tileId}` from public `tiles/{tileId}` and lock `users/{uid}.role` after creation | Prevents customers from reading trade rates or escalating their own role to `'dealer'` in Firestore | Gemini + `firestore-rules-author` |
| 2026-12-07 | Pin Firebase packages: `firebase_core ^5.2.0`, `firebase_auth ^7.1.0`, `cloud_firestore ^7.2.0`, `com.google.gms.google-services` `4.4.2` | Latest stable FlutterFire releases compatible with Flutter `3.50.2` / Dart `3.14.2` | Gemini (Phase 2B session) |
| 2026-12-07 | Set `kotlin.incremental=false` in `android/gradle.properties` | Prevents Windows NTFS file-locking failures (`Could not close incremental caches ... .tab`) during Flutter Android plugin compilation | Gemini (Phase 2B session) |
| 2026-12-07 | Tune Gradle JVM memory in `android/gradle.properties` to `-Xmx2560m -XX:MaxMetaspaceSize=768m` and `org.gradle.workers.max=2` | Flutter's default `-Xmx8G` crashed with `OutOfMemoryError` during R8 `--release` shrinking on Owner's 8 GB RAM Windows laptop | Gemini (Compare & Release session) |
| 2026-12-07 | Authorize Admin Catalog Editor via server-provisioned `admins/{uid}` collection rather than `users/{uid}.role` | Prevents any user from registering or escalating themselves to Admin from the client app; `admins/{uid}` is read-only to owner and non-writable by all clients | Gemini + `firestore-rules-author` |
| 2026-12-07 | Set app default theme mode to `ThemeMode.light` (Warm Ivory & Bronze) while retaining the Dark Mode switch | Owner requested light mode as default; matched `AppTheme.light()` navigation bar, chip, input, and button styling without `TextStyle` overrides to keep light/dark transitions assertion-free | Owner + Gemini |
| 2026-12-07 | Implement **Terra Atelier** typography via bundled static `.ttf` assets (`assets/fonts/`) instead of runtime `google_fonts` HTTP fetching | Guarantees instant offline showroom/warehouse rendering, zero CI/test network dependency, and identical cross-platform typography on Android and iOS | Gemini |
| 2026-12-07 | Implement semantic inventory status tokens via `ThemeExtension<TerraSemanticColors>` and tonal `TerraCard`/`TerraStatusPill`/`TerraMonoBadge` components | Keeps light (`#F7F3EE`/`#604630`/`#2E6A44`/`#8C5A1E`) and dark (`#161311`/`#E4C0A3`) modes cleanly extensible without partial `TextStyle.lerp` mismatches or hardcoded overlay badges | Gemini |
| 2026-12-07 | Upgrade Calculator state to Multi-Room (`List<CalculatorRoom>`) with per-room deductions, `Share Spec` modal, and bottom-sheet Room Type picker while preserving `selectTile` & `applyRoomPreset` | Appends new spaces cleanly for true multi-room estimates, avoids `AlertDialog`/`DropdownButton` narrow-screen overflow glitches across Android/iOS, and keeps Catalog/Detail/Compare/Test integrations 100% compatible | Gemini |
| 2026-12-08 | Generate Quote PDFs via pure-Dart `pdf ^3.13.1` + `printing ^5.15.1` using bundled Unicode `.ttf` fonts (`Raleway`/`PlayfairDisplay`) for `₹`, with Helvetica ASCII fallback | Ensures identical A4 PDF formatting across Android & iOS without missing-glyph Rupee boxes, supports native OS Share/Print/Save-to-Files without extra `Info.plist` keys, and keeps `QuotePdfGenerator` unit-testable | Gemini |
| 2026-12-08 | Verify live iOS runtime via Flutter `integration_test` + `flutter_driver` on GitHub Actions `macos-latest` iPhone Simulator | Lets the Owner verify real iOS app execution, Firebase init, layout geometry, and visual screenshots across all 4 tabs for free without owning a Mac or iPhone | Gemini |

## 6. Detailed Change Log

> Every session, however small, appends an entry here. Never overwrite history — only add to it.

| Timestamp | Model/Session | Change made |
|---|---|---|
| 2026-12-06 | Claude (planning) | Created `TECHNICAL_SPEC.md`, `PROJECT_STATE.md`, and draft folder skeleton. No executable code yet. |
| 2026-12-06 | Claude (merge session) | Merged `TECHNICAL_SPEC.md` and `PROJECT_STATE.md` into `PROJECT_MASTER.md`. No content removed; file cross-references updated to point to Part A / Part B. No executable code yet. |
| 2026-12-06 23:05 IST | Gemini (foundation session) | Analyzed workspace (found empty native Android template and no Flutter SDK). Installed Flutter `3.50.2` / Dart `3.14.2` to `C:\Users\Patel\develop\flutter`, added to User `PATH`, and pre-cached Android artifacts. Replaced native template with fresh Flutter project (`jktiles`, `com.jktiles`, Android+iOS). Added `flutter_riverpod ^3.5.0` and `go_router ^18.1.5`. Updated `analysis_options.yaml`, `AndroidManifest.xml`, and `Info.plist`. Created modular foundation in `lib/` (`main.dart`, `app.dart`, `core/config/app_config.dart`, `core/constants/app_constants.dart`, `core/theme/*`, `core/utils/platform_utils.dart`, `core/errors/*`, `core/network/network_client.dart`, `routes/app_router.dart`, `shared/*`, `features/home/presentation/*`), `assets/` placeholders, and `test/widget_test.dart`. Verified `flutter analyze` (0 issues), `flutter test` (2/2 passed), and `flutter build apk --debug` (`app-debug.apk` built). Saved `PROJECT_MASTER.md` and initialized Git. |
| 2026-12-06 23:42 IST | Gemini (foundation verification) | Downloaded and installed Android SDK `cmdline-tools;latest` (`commandlinetools-win-17093898_latest.zip`, SHA-1 verified), accepted Android SDK licenses, and verified `[√] Android toolchain` in `flutter doctor`. Installed and launched `app-debug.apk` on physical Android device `SM M526B` (`PID 30237`, zero errors). Added `test/core_foundation_test.dart`; verified `flutter analyze` (0 issues) and `flutter test` (`6/6` passed). Tracked generated `devtools_options.yaml`, updated `PROJECT_MASTER.md`, and committed to Git. |
| 2026-12-07 00:00 IST | Gemini (Phase 2A session) | Gathered Owner requirements (Customers & Dealers, Tile Catalog & Search, Area & Box Calculator, Firebase Auth+DB target, Luxury Stone & Gold theme). Updated theme (`app_colors.dart`, `app_theme.dart`, `theme_provider.dart`), constants (`app_constants.dart`), and built modular features under `lib/features/catalog/`, `lib/features/calculator/`, `lib/features/inquiry/`, and `lib/features/auth/`, plus responsive 4-tab `AppShell` (`shared/widgets/app_shell.dart`) and `GoRouter` (`routes/app_router.dart`). Removed superseded `home_screen.dart`. Fixed card layout overflow and theme text-style lerp mismatch caught during testing. Verified `flutter analyze` (0 issues), `flutter test` (`9/9` passed), `flutter build apk --debug`, and live cold-launch on `SM M526B` (`PID 8151`, 0 errors). Updated `PROJECT_MASTER.md` and committed to Git. |
| 2026-12-07 00:54 IST | Gemini (Phase 2B Firebase session) | Signed into Firebase CLI (`coding3412@gmail.com`), created project `jktiles-app-2026`, registered Android & iOS apps, downloaded `google-services.json` and `GoogleService-Info.plist`, generated `lib/firebase_options.dart`, and configured `com.google.gms.google-services` (`4.4.2`). Added `firebase_core ^5.2.0`, `firebase_auth ^7.1.0`, `cloud_firestore ^7.2.0`. Implemented `FirebaseAuthRepository`, `FirestoreTileCatalogRepository`, and `FirestoreInquiryRepository`, initialized Firebase in `main.dart`, and updated `AccountScreen` / `InquiryScreen` + `AuthException`. Delegated `firestore.rules` authoring to `firestore-rules-author`; created `.firebaserc`, `firebase.json`, `firestore.indexes.json` and deployed Firestore `(default)` database, rules, indexes, and Auth (`emailPassword`, `anonymous`). Added `kotlin.incremental=false` in `android/gradle.properties`. Verified `flutter analyze` (0 issues), `flutter test` (`9/9` passed), `flutter build apk --debug`, and cold-launch on `SM M526B` (`PID 27474`, 0 errors). Updated `PROJECT_MASTER.md` and committed to Git. |
| 2026-12-07 01:14 IST | Gemini (Favorites, Export & CI session) | Confirmed `1` live Firebase Auth guest user from phone testing. Built Saved Favorites (`lib/features/favorites/`, heart toggles on `CatalogScreen` & `TileDetailScreen`, `Favorites` filter chip) and Quote Export Preview / Dealer CSV (`lib/features/inquiry/domain/quote_formatter.dart`, `InquiryScreen`). Delegated `users/{userId}/favorites/{tileId}` rules to `firestore-rules-author` and deployed updated `firestore.rules` to `jktiles-app-2026`. Added `.github/workflows/ci.yml` for lint/test, Android APK, and macOS iOS (`--no-codesign`) builds. Expanded `test/core_foundation_test.dart` (`11/11` tests passing, `0` analyze issues). Built APK (`105.3s`) and launched on `SM M526B` (`PID 4934`, 0 errors). Updated `PROJECT_MASTER.md` and committed to Git. |
| 2026-12-07 01:30 IST | Gemini (Branding & UX polish session) | Confirmed `3` live Firebase Auth accounts on `jktiles-app-2026`. Generated luxury gold monogram logo (`assets/images/jktiles_logo.jpg`), registered asset in `pubspec.yaml`, created `lib/shared/widgets/jktiles_logo.dart`, updated `CatalogScreen` & `StatusScreen`, and generated all Android (`mipmap-*`) and iOS (`AppIcon.appiconset`) launcher icon PNGs. Added Calculator 1-tap room presets (`CalculatorController.applyRoomPreset`, `CalculatorScreen`), clickable Inquiry receipt preview (`InquiryScreen._showSubmissionDetails`), and `tool/seed_firestore.mjs` for seeding Cloud Firestore. Expanded `test/core_foundation_test.dart` (`12/12` tests passing, `0` analyze issues). Built APK (`68.5s`) and launched on `SM M526B` (`PID 11157`, 0 errors). Updated `PROJECT_MASTER.md` and committed to Git. |
| 2026-12-07 02:00 IST | Gemini (Compare & Release session) | Built Side-by-Side Tile Compare (`lib/features/catalog/presentation/compare_providers.dart`, `compare_screen.dart`, `/compare` route, toggles on `CatalogScreen` & `TileDetailScreen`). Added `status` field & formatted timestamps to `InquirySubmission` / `FirestoreInquiryRepository` / `InquiryScreen`. Diagnosed JVM `OutOfMemoryError` (`-Xmx8G` on 8 GB RAM host) during `--release` R8 build; tuned `android/gradle.properties` (`-Xmx2560m`, `workers.max=2`) and removed crash log. Verified `flutter analyze` (0 issues), `flutter test` (`13/13` passed), `flutter build apk --release` (`52.0 MB`, `144.9s`), and live release APK launch on `SM M526B` (`PID 19442`, 0 errors). Updated `PROJECT_MASTER.md` and committed to Git. |
| 2026-12-07 02:23 IST | Gemini (Firestore Seed session) | Replaced `tool/seed_firestore.mjs` with `tool/seed_firestore.cjs` and ran against `jktiles-app-2026` using temporary `firebase-admin` in `%TEMP%` and Owner's downloaded service account key (never committed). Verified `10 tiles` and `10 dealer_prices` documents live in Cloud Firestore. Updated `PROJECT_MASTER.md` and committed to Git. |
| 2026-12-07 02:35 IST | Gemini (Admin Catalog Editor session) | Added `AppUser.isAdmin` (`admins/{uid}` lookup in `FirebaseAuthRepository`), `saveTile`/`deleteTile` in `TileCatalogRepository` & `FirestoreTileCatalogRepository`, `AdminCatalogScreen`, `AdminTileFormScreen`, `/admin-catalog` & `/admin-catalog/edit` routes, Admin entry buttons in `CatalogScreen` & `AccountScreen`, and `tool/grant_admin.cjs`. Delegated `firestore.rules` update (`isAdmin()`, `admins/{userId}`, validated admin writes on `tiles` & `dealer_prices`) to `firestore-rules-author` and deployed to `jktiles-app-2026`. Added Admin widget test (`14/14` tests passing, `0` analyze issues). Built release APK (`52.4 MB`, `78.2s`) and launched on `SM M526B` (`PID 31888`, 0 errors). Updated `PROJECT_MASTER.md` and committed to Git. |
| 2026-12-07 02:44 IST | Gemini (Admin grant session) | Ran `tool/grant_admin.cjs` for `coding3412@gmail.com` (`uid: qAm0IBYe8dbRqhnj514GXiTJNYU2`), creating `admins/qAm0IBYe8dbRqhnj514GXiTJNYU2` in Cloud Firestore `jktiles-app-2026`. Updated `PROJECT_MASTER.md` and committed to Git. |
| 2026-12-07 03:07 IST | Gemini (GitHub & iOS CI session) | Verified `IPHONEOS_DEPLOYMENT_TARGET = 15.0` matches Firebase iOS podspecs (`firebase_core`, `firebase_auth`, `cloud_firestore`). Added `origin` remote (`https://github.com/CodingPersonality/jktiles.git`), pushed `main`, and verified GitHub Actions run `#47703913667` passed all jobs (`Analyze & Test`, `Android Debug APK`, and macOS `iOS Build Check (No Codesign)`). Updated `PROJECT_MASTER.md` and pushed to GitHub. |
| 2026-12-07 17:45 IST | Gemini (Default Light Mode session) | Changed `ThemeModeNotifier.build()` in `lib/core/theme/theme_provider.dart` to `ThemeMode.light` (Warm Ivory & Bronze). Added matching `enabledBorder`/`focusedBorder`, `chipTheme`, `navigationBarTheme`, and `filledButtonTheme` to `AppTheme.light()` in `lib/core/theme/app_theme.dart` without partial `TextStyle` overrides. Updated `test/core_foundation_test.dart` so the theme toggle test asserts light mode on launch and dark mode after toggling. Verified `flutter analyze` (0 issues), `flutter test` (14/14 passing), and `flutter build apk --release` (`app-release.apk`, 52.4 MB). Updated `PROJECT_MASTER.md` and pushed to GitHub. |
| 2026-12-07 17:54 IST | Gemini (Device verification) | Installed updated light-mode `app-release.apk` onto physical Android device `SM_M526B` over wireless ADB and verified cold launch (`com.jktiles.jktiles/.MainActivity`, `TotalTime: 2127ms`, `PID 23730`, 0 runtime errors). |
| 2026-12-07 18:35 IST | Gemini (Terra Atelier redesign session) | Implemented the complete **Terra Atelier** design system from `design.md`: downloaded & bundled static `.ttf` fonts (`PlayfairDisplay-SemiBold.ttf`, `Raleway-Regular.ttf`, `Raleway-SemiBold.ttf`, `SplineSansMono-Medium.ttf`) in `assets/fonts/` and `pubspec.yaml`; replaced `app_colors.dart`, `app_theme.dart`, `app_constants.dart`, `responsive.dart` with Terra Atelier light/dark Material 3 color schemes, `TerraSemanticColors` extension, `TerraTypography` (`tabular-nums`, `mono-sm`), `AppMotion` reduced-motion helpers, `44px` capsule chips/buttons, hairline borders, and tonal surface elevation (`0`); added `TerraFormat` (`lib/core/utils/terra_format.dart`) for Indian INR grouping (`₹18,295.20`), 2-decimal `sq.ft`, and `× mm` dimensions; created shared `lib/shared/widgets/terra_components.dart` (`TerraCard`, `TerraStatusPill`, `TerraMonoBadge`, `TerraMotionTap`); updated `app_shell.dart`, `adaptive_scaffold.dart`, `error_view.dart`, `app_router.dart`, all feature screens (`catalog`, `tile_swatch_preview`, `tile_detail`, `compare`, `calculator`, `inquiry`, `quote_formatter`, `account`, `admin_catalog`, `admin_tile_form`, `status_screen`), and native Android (`launch_background.xml`, `styles.xml`) + iOS (`LaunchScreen.storyboard`) launch surfaces; fixed narrow-viewport `390px` row overflows caught by tests; added `TerraFormat`, theme, and `390px` mobile-first viewport widget tests; verified `flutter analyze` (0 issues), `flutter test` (`17/17` passed), `flutter build apk --release` (`52.6 MB`, `168.0s`), and live launch on `SM_M526B` (`PID 18834`, 0 errors). |
| 2026-12-07 23:03 IST | Gemini (Calculator Pro Multi-Room session) | Upgraded only the Calculator feature (`lib/features/calculator/domain/tile_calculation.dart`, `lib/features/calculator/presentation/calculator_providers.dart`, `lib/features/calculator/presentation/calculator_screen.dart`, plus `showBadges` flag on `TileSwatchPreview`) to **Calculator Pro — Multi-Room & Deductions** per Owner's design spec while preserving `AppShell` navigation, existing Catalog/Detail/Compare hooks, role-based Dealer/Customer pricing, and all existing tests. Added `CalculatorRoom` (with `Floor`/`Wall`/`Floor + Wall` `SpaceSurfaceType`, inline editable room name, `L × W` / `Total Area`, `Deduct`, ft ↔ m unit conversion), `CompanionMaterialsEstimate` (tile adhesive bags, grout kg, spacer packs), 20-type **Add Room** modal with mobile-friendly bottom-sheet Room Type picker, quick live-catalog SKU switcher, 5-step wastage pills (`0%–20%`) + fine slider, `Share Spec` modal + clipboard copy, and responsive `390px` layout fixes (`isExpanded: true` + ellipsis on preset dropdown, `Flexible` breakdown values). Added multi-room unit & `390px` widget tests (`19/19` passing), verified `flutter analyze` (`0` issues), `flutter build apk --release` (`53.0 MB`, `87.3s`), and live launch on `SM_M526B` (`PID 24190`, `3192 ms`, 0 runtime errors). |
| 2026-12-07 23:12 IST | Gemini (Random Room default flow) | Renamed default starter room in `CalculatorState` from `Living Room` (`Living Room Tiles`) to `Random Room` (`roomType: 'None'`, `isDefault: true` on `CalculatorRoom`), and updated `CalculatorController.addRoom` so the first user-added room replaces `Random Room` while subsequent rooms append normally. Updated unit and `390px` widget tests (`19/19` passed), verified `flutter analyze` (`0` issues), built `app-release.apk` (`53.0 MB`, `68.3s`), and verified cold launch on `SM_M526B` (`PID 29213`, `1555 ms`, 0 errors). |
| 2026-12-07 23:18 IST | Gemini (Wastage pills polish) | Removed the `Slider` from `_WastageSectionCard` in `lib/features/calculator/presentation/calculator_screen.dart` and aligned the five percentage pills (`0%`, `5%`, `10%`, `15%`, `20%`) across an equal-width 5-column row. Updated `test/core_foundation_test.dart` to assert no `Slider` and `15%` pill selection (`19/19` passed), verified `flutter analyze` (`0` issues), built `app-release.apk` (`52.7 MB`, `76.0s`), and verified cold launch on `SM_M526B` (`PID 31592`, `1315 ms`, 0 errors). |
| 2026-12-07 23:30 IST | Gemini (Exact Calculator UI match) | Rebuilt `lib/features/calculator/presentation/calculator_screen.dart` to match the Owner's uploaded reference layout pixel-for-pixel across every section & tonal surface (`surfaceContainerLowest` white cards, solid `primary` `#604630` selected SKU/mode/wastage pills, `surfaceContainerLow` `#FAF6F1` material sub-card & above-field labeled room inputs, `secondaryContainer` `#F0DCCD` unit/space/add-room pills, `successContainer` `#DCF0E2` stock badge, and `surfaceContainer` `#F2ECE5` bottom `TOTAL BOXES` / `PROJECT TOTAL` summary card with `Add to Quote` & `Share Spec` pills) while supporting dark mode (`AppColors.dark*`) and keeping `Random Room` replacement & multi-room math intact. Updated `test/widget_test.dart` and `test/core_foundation_test.dart` (`19/19` passing at `390px` & `800px`), verified `flutter analyze` (`0` issues), built `app-release.apk` (`52.6 MB`, `87.6s`), and verified cold launch on `SM_M526B` (`PID 4963`, `2089 ms`, 0 runtime errors). |
| 2026-12-07 23:35 IST | Gemini (Empty Selected Material state) | Removed default quick-tile pills and preset dropdown/card from `_MaterialSectionCard` in `lib/features/calculator/presentation/calculator_screen.dart`; replaced unselected state with `"No tiles selected"` prompt inside the `#FAF6F1` box until a tile is picked via `+ Add` (with `×` clear button once selected). Updated `test/core_foundation_test.dart` to verify `"No tiles selected"` and `+ Add` tile selection (`19/19` passed), `flutter analyze` (`0` issues), and `flutter build apk --release` (`52.6 MB`, `75.7s`). |
| 2026-12-07 23:46 IST | Gemini (Room Type scroll affordance) | Replaced plain Room Type picker sheet in `lib/features/calculator/presentation/calculator_screen.dart` with `_RoomTypePickerSheet` featuring header count (`20 room types · Scroll for more options` + `20 TYPES` badge), persistent `Scrollbar(thumbVisibility: true)`, and bottom fade + tappable `"Scroll down for more"` pill indicator. Updated `test/core_foundation_test.dart` (`19/19` passed), verified `flutter analyze` (`0` issues), built `app-release.apk` (`52.6 MB`, `127.8s`), and verified cold launch on `SM_M526B` (`PID 13772`, `1601 ms`, 0 runtime errors). |
| 2026-12-07 23:53 IST | Gemini (Custom Other room option) | Added `'Other'` to `CalculatorRoomTypeCatalog.types` in `lib/features/calculator/domain/tile_calculation.dart` and updated `_AddRoomDialog` in `lib/features/calculator/presentation/calculator_screen.dart` to reveal an empty `'Custom Room Name'` `TextField` (with non-empty validation) below the selector whenever `'Other'` is selected. Updated `test/core_foundation_test.dart` (`Home Office` custom room assertion, `19/19` passed), verified `flutter analyze` (`0` issues), built `app-release.apk` (`52.7 MB`, `120.4s`), and verified cold launch on `SM_M526B` (`PID 17153`, `1268 ms`, 0 runtime errors). |
| 2026-12-08 01:14 IST | Gemini (Quote Pro Inquiry modernization) | Updated `lib/features/inquiry/presentation/inquiry_screen.dart` to the **Quote Pro — Smart Estimate** Terra Atelier design while preserving all existing Inquiry features, Firestore schema, role-based pricing security, and other app screens untouched: added AppBar `<N> SKUs` pill, `Customer Details` card (`Edit`/`Done` toggle between `#FAF6F1` compact summary & responsive 2-column `Phone`/`Site` inputs + `Delivery Notes` + safe post-frame user name prefill), `Line Items (N)` header + `#604630` `+ Add Tile` searchable catalog picker sheet, empty-state card with `Add Tile` & `Browse Catalog`, `#FFFFFF` itemized cards (`64×64` `TileSwatchPreview`, SKU `TerraMonoBadge`, `TerraStatusPill`, remove button, `- / +` box stepper, `tabular-nums` coverage & INR subtotal), `#F2ECE5` `TOTAL BOXES`/`EST. PROJECT TOTAL` footer (`Export Quote` + double-tap-guarded `Submit Inquiry`), and upgraded `Recent Inquiries` cards. Fixed `showModalBottomSheet` stacking under `AppShell`'s `NavigationBar`/`SnackBar` via `useRootNavigator: true` and added `_copyQuoteAndClose` so CSV/text copy dismisses cleanly before clipboard I/O. Added `390px` Inquiry mobile widget test in `test/core_foundation_test.dart` (`20/20` tests passing), verified `flutter analyze` (`0` issues), built `app-release.apk` (`52.6 MB`, `128.7s`), and verified cold launch on `SM_M526B` (`PID 13928`, `1083 ms`, 0 runtime errors). |
| 2026-12-08 01:34 IST | Gemini (Exact Quote Pro UI match) | Rebuilt `lib/features/inquiry/presentation/inquiry_screen.dart` plus `InquiryTaxDiscountNotifier` & `InquiryDraftsNotifier` (`lib/features/inquiry/presentation/inquiry_providers.dart`) and optional discount/GST summary lines in `QuoteFormatter` (`lib/features/inquiry/domain/quote_formatter.dart`) to reproduce every section, surface tint, typography token, pill, and action from the Owner's uploaded Quote Pro reference screenshot on Inquiry only: sticky `JK Tiles & Ceramics / Quote Pro · v0.2.0` AppBar with `<N> SKUs` pill, white `Customer Details` card (`CLIENT` eyebrow, above-field labels on `#FAF6F1` rounded inputs, `Edit`/`Done` summary toggle), white line-item cards (framed swatch, mono SKU + rate, `#F0DCCD` room/category tag, crimson `Remove`, circular `− / +` steppers, `₹` subtotal + `sq.ft (pcs)`), white **Discount & Tax** card (`Trade Discount: 0/5/10/15%` & `GST Slab: 0/5/12/18%` pills), `#F2ECE5` `TOTAL BOXES / GRAND TOTAL` tonal card (`Total Coverage`, `Tiles Subtotal`, green `Discount`, `GST`, `Share Quote`, `Save as Draft`, `Save Quote`), and `Saved Quotes` section with `All`/`Draft` filter pills and `Load`/`Share`/`Delete` actions (keeping Firestore `inquiries` security rules `allow delete: if false` respected). Updated `test/widget_test.dart` and `test/core_foundation_test.dart` (`20/20` tests passing at `390px`), verified `flutter analyze` (`0` issues), built `app-release.apk` (`52.8 MB`, `129.1s`), and verified cold launch on `SM_M526B` (`PID 18188`, `1809 ms`, 0 runtime errors). |
| 2026-12-08 01:55 IST | Gemini (PDF Quote creation & share) | Added `pdf ^3.13.1` and `printing ^5.15.1` to `pubspec.yaml`; created `lib/features/inquiry/domain/quote_pdf_generator.dart` (`QuotePdfGenerator.generate` and `buildFileName`) generating A4 Terra Atelier branded PDF quotes with bundled `Playfair Display`, `Raleway`, and `Spline Sans Mono` fonts (verified `₹`/`×`/`·`/`²` glyph support and safe ASCII fallback when assets aren't bound), company header + logo, client/site details, role pricing tier, itemized material schedule table, and total/discount/GST summary. Wired PDF creation directly into `_showQuotePreview` and `_shareSavedEntry` in `lib/features/inquiry/presentation/inquiry_screen.dart`, adding **`Share PDF`** (`Printing.sharePdf`) and **`Preview / Print PDF`** (`Printing.layoutPdf`) alongside preserved **`Copy CSV`** and **`Copy Text`** buttons. Added PDF generation unit test + Share modal assertions in `test/core_foundation_test.dart` (`21/21` passing, `flutter analyze` 0 issues), built `app-release.apk` (`58.4 MB`, `258.7s`), and verified cold launch on `SM_M526B` (`PID 27067`, `1118 ms`, 0 runtime errors). |
| 2026-12-08 02:01 IST | Gemini (Free iOS Simulator CI setup) | Added `integration_test` and `flutter_driver` (`sdk: flutter`) to `dev_dependencies` in `pubspec.yaml`; created `integration_test/ios_smoke_test.dart` (full 4-tab walkthrough covering Catalog, Calculator `Add Room`, Inquiry `+ Add Tile` + Discount/GST + PDF `Share Quote` modal, and Account with screenshot capture) and `test_driver/integration_test.dart` (`integrationDriver` screenshot writer saving PNGs to `build/ios_screenshots/`). Updated `.github/workflows/ci.yml` `build_ios` job (`macos-latest`, plus `workflow_dispatch` manual trigger) to dynamically boot an available iPhone Simulator via `xcrun simctl`, execute `flutter drive`, capture screenshots, and upload the `ios-simulator-screenshots` artifact cleanly (`retention-days: 14`). Verified `flutter analyze` (`0` issues) and `flutter test` (`21/21` passed). |
| 2026-12-08 02:24 IST | Gemini (CI Node 24 upgrade) | Upgraded GitHub Actions workflow steps in `.github/workflows/ci.yml` from `@v4` to Node.js 24-native versions (`actions/checkout@v7`, `actions/setup-java@v5`, and `actions/upload-artifact@v7`) to clear all 4 Node.js 20 & `setup-java v4` deprecation warnings cleanly. Pushed to `origin/main` to trigger a fresh warning-free CI run. |
| 2026-12-08 09:22 IST | Gemini (Empty default phone input) | Removed the sample phone placeholder (`hintText: '9876543210'`) from `Phone / WhatsApp` inside `_CustomerDetailsCard` and made `hintText` nullable on `_LabeledInputField` in `lib/features/inquiry/presentation/inquiry_screen.dart` so the phone input displays blank by default. Updated `test/core_foundation_test.dart` to assert no default number appears on Inquiry (`21/21` passing, `flutter analyze` 0 issues), built `app-release.apk` (`58.4 MB`, `171.3s`), and verified cold launch on `SM_M526B` (`PID 4974`, `2036 ms`, 0 runtime errors). |
| 2026-12-08 12:43 IST | Gemini (Free iOS artifact exports in CI) | Updated `.github/workflows/ci.yml` `build_ios` job on `macos-latest` to package `build/ios/iphoneos/Runner.app` into `Payload/` as `jktiles-ios-unsigned.ipa` (for free personal-Apple-ID sideloading via Sideloadly/AltStore) and package `build/ios/iphonesimulator/Runner.app` as `jktiles-ios-simulator-app.zip` (for interactive browser testing on Appetize.io), uploading both directly with `actions/upload-artifact@v7` (`archive: false`). Pushed to `origin/main`. |
| 2026-12-09 15:37 IST | Gemini (JK Trading Co. PDF format) | Replaced `lib/features/inquiry/domain/quote_pdf_generator.dart` with the Owner's new **JK Trading Co.** A4 Landscape Quotation PDF template: espresso-sandstone top accent bar, `JK Trading Co.` Bengaluru address/phone/email header + dynamic `Date` & `Day` card, `CUSTOMER NAME` (with Phone pill) & `CUSTOMER ADDRESS:` strip, 7-column `Materials` table (`S.No.`, `Tile & SKU`, `Size`, `Rate (sq.ft)`, `Total Square Feet`, `Qty`, `Amount`), `BUSINESS BANK ACCOUNT DETAILS` (HDFC Bank, C C Kalyan Nagar, `50200003530723`, `HDFC0000353`, `9886066770-6@ybl`) alongside a crisp vector **UPI Payment QR code** (`pw.BarcodeWidget` encoding `upi://pay?...&am=<grandTotal>&...`), CGST/SGST 50/50 split + espresso `GRAND TOTAL` callout, and `Thank you for your business — JK Trading Co., Bengaluru` footer. Used bounded `CrossAxisAlignment.start` rows in `MultiPage` after catching an unbounded-stretch `PdfException` during testing. Verified `flutter analyze` (`0` issues), `flutter test` (`21/21` passed), `app-release.apk` (`59.6 MB`, `86.6s`), and live cold launch on `SM_M526B` (`PID 5129`, `1682 ms`, 0 runtime errors). |
| 2026-12-09 16:04 IST | Gemini (Quote PDF visual fix) | Identified from Owner's PDF screenshot that `borderRadius: 999` on the ~20pt Phone pill caused `package:pdf`'s Bezier corner curves to overshoot across the canvas (`#F0DCCD` diagonal bleed obscuring the header band & Customer Name box). Updated `lib/features/inquiry/domain/quote_pdf_generator.dart` to use `PageTheme.buildBackground` (`#F3ECE4` page backdrop + framed `#FFFFFF` rounded sheet + top 3-segment espresso/sandstone accent bar), safe bounded corner radii (`<= 9pt`), flush `164pt` aligned Bank Account and Grand Total bottom panels, and verified all 319 PDF Bezier curves strictly within page bounds. Verified `flutter analyze` (`0` issues), `flutter test` (`21/21` passed), `app-release.apk` (`59.6 MB`, `81.9s`), and live launch on `SM_M526B` (`PID 16420`, `WaitTime: 3115 ms`, 0 runtime errors). |
| 2026-12-09 16:28 IST | Gemini (App Rename & Live Salesmen Ledger) | Renamed the application from `JKtiles` to **`JK Tiles Co.`** across `lib/core/config/app_config.dart`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `lib/features/inquiry/presentation/inquiry_screen.dart`, `lib/features/inquiry/domain/quote_formatter.dart`, `test/widget_test.dart`, `test/core_foundation_test.dart`, and `integration_test/ios_smoke_test.dart` (preserving `JK Trading Co.` in the Quotation PDF header). Built the new **Salesmen & Distributors Directory + Live Ledger** feature: `lib/features/salesmen/domain/salesman_models.dart` (`SalesmanProfile`, `SalesmanLedgerEntry`, `SalesmanLedgerSummary` with chronological running balance calculation), `lib/features/salesmen/data/salesmen_repository.dart` + `firestore_salesmen_repository.dart` (real-time Firestore streams + offline `LocalSalesmenRepository`), `salesmen_providers.dart`, `salesmen_directory_screen.dart` (Team Live Overview KPI banner, search, role pills, open directory cards), `salesman_ledger_screen.dart` (account balance breakdown, filterable chronological ledger timeline, `+ Add Entry`, printable/copyable Ledger Statement, Admin delete), and `salesman_form_sheet.dart`. Wired the 5th **Salesmen** navigation tab and `/salesmen/:id` route in `app_constants.dart`, `app_router.dart`, `app_shell.dart`, and iOS integration smoke test. Delegated `firestore.rules` updates to `firestore-rules-author` (open read `allow read: if true` on `salesmen` and `salesmen/{salesmanId}/ledger`, validated non-anonymous `create` on ledger, Admin writes for directory/edits), deployed rules to `jktiles-app-2026`, and seeded 4 live salesmen/distributors + 9 ledger entries via `tool/seed_salesmen.cjs`. Fixed narrow-screen target row layout caught during `390px` viewport testing (`23/23` tests passing, `flutter analyze` `0` issues). |
| 2026-12-09 16:45 IST | Gemini (Salesmen-only cleanup) | Per Owner's request, removed **Distributor** from every screen, model, filter, form, rule, and seed script while keeping the **Salesmen** directory and live ledger intact: removed `SalesmanRoleType` enum (`roleType` fixed to `'salesman'` in `salesman_models.dart`), replaced role filter pills with `All / Active / Inactive` (`SalesmenStatusFilter` in `salesmen_providers.dart`), updated `salesmen_directory_screen.dart` (title `'Salesmen'`), `salesman_ledger_screen.dart`, `salesman_form_sheet.dart`, `salesmen_repository.dart`, `firestore_salesmen_repository.dart`, `test/core_foundation_test.dart`, and `integration_test/ios_smoke_test.dart`. Delegated `firestore.rules` update (`data.roleType == 'salesman'`) to `firestore-rules-author`, deployed to `jktiles-app-2026`, and cleaned up legacy `dst-*` docs while seeding 4 salesmen (`Arjun Rao`, `Vikram Nair`, `Rohit Verma`, `Meera Kulkarni`) + 9 ledger entries via `tool/seed_salesmen.cjs`. Verified `Select-String` found zero remaining distributor references, `flutter analyze` (`0` issues), and `flutter test` (`23/23` passed). |
| 2026-12-09 17:10 IST | Gemini (Invite-Only Team Auth & Admin Provisioning) | Converted the entire app into a private company portal exclusively for Admin-provisioned **Salesmen & Company Team** members with multi-layer security: removed public self-registration and anonymous guest sign-in (`auth_repository.dart`, `firebase_auth_repository.dart`, `account_screen.dart`, `firestore_inquiry_repository.dart`); added `UserRole.salesman` & `UserRole.team`, `isActive`, `mustChangePassword`, and secondary `FirebaseApp('adminProvisioner')` provisioning inside `FirebaseAuthRepository.createTeamAccount` so the Admin stays signed in while creating salesman/team logins and optional linked `salesmen/{uid}` ledger profiles; added mandatory router gate (`authGateEnabledProvider` + `_RouterAuthNotifier` redirecting unauthenticated/inactive sessions to `/login` `TeamLoginScreen`) with re-authentication password change (`changeOwnPassword`), password reset (`sendPasswordReset`), and Admin-only `/admin-team` (`AdminTeamScreen`) with strong random password generator, copyable credential summary, and instant activate/deactivate revocation; locked down `firestore.rules` via `firestore-rules-author` (`isTeamMember()` required for all `tiles`, `salesmen`, `ledger`, `favorites`, and `inquiries` reads, and `allow create: if isAdmin()` on `users/{userId}` preventing outsider self-provisioning) and deployed to `jktiles-app-2026`; normalized Admin's `users` doc and verified `25/25` automated tests (`flutter analyze` `0` issues). |
| 2026-12-09 17:38 IST | Gemini (Password Reset Page & In-App Recovery) | Diagnosed Owner's screenshot showing `"Error encountered: The selected page mode is invalid."` on `jktiles-app-2026.firebaseapp.com/__/auth/action` (triggered when `mode`, `oobCode`, or `apiKey` are missing/mangled by email clients or default hosting config, with no Web App registered yet). Created Firebase Web App (`JK Tiles Co. Web`, `1:906604867456:web:b3b6bddf52909c221f9b65`), added `"hosting"` + `"anonymous": false` in `firebase.json`, built & deployed a custom Terra Atelier security-hardened handler at `https://jktiles-app-2026.web.app/auth-action.html` (`hosting/public/auth-action.html` + `index.html`) with HTTP `Referrer-Policy: no-referrer`, `X-Frame-Options: DENY`, `Cache-Control: no-store`, pinned Web API key, `&amp;`/wrapper URL healing, XSS-safe `textContent` DOM updates, and live Identity Toolkit verification (`status: 200`, `PASSWORD_RESET`). Added native in-app recovery (`verifyPasswordResetCode` + `confirmPasswordReset` + `PreviewAuthRepository.extractResetCode`) and the two-tab **Password Recovery** sheet inside `TeamLoginScreen`, updated `FirebaseAuthRepository.sendPasswordReset` with `ActionCodeSettings` pointing to `auth-action.html`, and verified `flutter analyze` (`0` issues) + `27/27` tests passing. |

## 7. Core Requirements Reminder (do not lose these)

- Built from scratch, no inherited/legacy code.
- Flutter + Dart, Android + iOS.
- Owner has no coding background — explain nothing in jargon without also stating plainly what it means for the app.
- Owner cannot test iOS physically — always take the safer, more portable technical path.
- App must be professional, secure, robust, and error-free from the foundation phase onward.
- All tooling/dependencies must be kept at latest stable versions.
- App must be fully responsive across all modern screen sizes on both platforms.
- Every AI model must read this file before working, and update this file after working — every time, no exceptions.

---
*End of file — append new entries to the relevant Part B tables above this line, keep history intact.*

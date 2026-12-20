# Hungry Walrus

Android nutrition tracking app. Local-first, no backend. Kotlin + Jetpack Compose.

## Stack
- Language: Kotlin
- UI: Jetpack Compose
- Local storage: Room database
- External API: Open Food Facts (free, no auth required)
- External API: USDA FoodData Central (free, API key required; the user enters it in app Settings at runtime, it is not a build input)
- Min SDK: 29 (Android 10)
- Target / compile SDK: 35
- JDK: 17

## Core features
- User-defined nutrition plan (daily calorie and macronutrient targets, manually entered)
- Meal logging with manual entry or search via food database APIs
- Daily progress view showing intake against plan
- Rolling 7-day and 28-day summary views

## Project structure
- `/app` — Android application source
- `/docs` — long-lived project documentation
  - `requirements.md` — product requirements
  - `architecture.md` — technical architecture (current state, binding)
  - `design.md` — UI/UX specification (binding)
  - `notes.md` — the product owner's working notes
- `/scripts` — developer utilities (not used by the build)
- `.claude/agents/` — role definitions: architect, designer, developer, code-reviewer, qa, devops

## Commands
- Build and unit test: `./gradlew build test`
- Debug APK: `./gradlew assembleDebug`
- CI: `.github/workflows/ci.yml` runs `./gradlew build test` on every pull request and on pushes to `main` (ubuntu-latest, JDK 17, Gradle caching). A pull request is mergeable only when it is green.
- Release APK (signed when `HW_KEYSTORE_PATH`, `HW_KEYSTORE_PASSWORD`, `HW_KEY_ALIAS`, `HW_KEY_PASSWORD` are set, otherwise unsigned): `./gradlew assembleRelease`
- Release: pushing a `v*` tag runs `.github/workflows/release.yml` (build, test, signed APK, GitHub Release); it can also be run manually. Setup and sideloading are in `docs/release.md`.
- Further commands are added by the devops role.

## Work order
The app has three layers: data → domain → ui. A change that spans layers is done in that order, because each layer depends on the one before it. Do not work on a layer before the layers it depends on are merged.

## Rules
- `docs/architecture.md` and `docs/design.md` are binding. Do not deviate from them. If one seems wrong or incomplete, stop and report it; changes to either document need the product owner's approval.
- Write tests only for code in this project. Do not test 3rd party libraries or builtin language libraries.
- Delete obsolete files. Do not leave stubs or empty placeholders.
- Code comments describe current behaviour or rationale. Never reference review comments, findings, tracking IDs, or the backlog.
- Work is complete only when `./gradlew build test` passes.
- Deferred work: anything valid not done in the current change becomes a GitHub issue created with `gh api` (REST; `gh issue` is blocked), labelled `backlog` + type (`feature`/`code-quality`/`bug`) + area (`area:data|domain|ui|build`), and is listed in the pull request description. A pull request that completes an issue says `Fixes #n` in its description.
- Per-change notes (what was built, deviations, tests, files changed) go in the pull request description, not in files in the repository.

## Key decisions
- All user data stored locally on device. No cloud sync, no user accounts.
- Internet access is only for nutrition data lookups via food database APIs.
- English only, UK formatting conventions (dd/MM/yyyy, comma for thousands).
- Metric units. Energy in kilocalories (kcal).

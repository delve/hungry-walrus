# Backlog

Deferred work, open findings and feature requests. Threads append here when they defer something; remove an item in the PR that completes it.

Format: `- [area] summary — source`

## Features
- [data/ui] Add serving size to the food cache so the 100% button works for more foods (design.md 8.4) — notes.md TODO
- [ui] All input boxes start empty when a screen opens; weights and some other inputs currently keep the last value — notes.md TODO

## Code quality
- [ui] Reword code comments that cite old review IDs (O10, O13, O14, W03, W07) so they describe behaviour instead. Locations: `WeightEntryScreen.kt:59`, `BarcodeScanScreen.kt:159`, `AddEntryViewModelTest.kt` (64, 578, 601, 630, 657, 691), `EditIngredientSheetFormatTest.kt` (12, 88) — review W01
- [ui] `quickWeightChips` doesn't sort `options`; either sort internally or clarify design.md 5.5 that callers must pass ascending values — review O01
- [ui] `ui/component/package-info.kt` has a stale "TODO: Implement shared UI components" listing components that already exist — review O02

## DevOps
- [devops] Release workflow, signing and sideloading docs (devops brief): signed release APK workflow, signing key and GitHub secrets docs, sideloading docs in `docs/release.md`
- [devops] Robolectric DAO tests download the Android SDK jar from Maven Central at test time, so a network error fails CI intermittently. Cache the jar between runs or make it available offline

# Phase 6 Implementation Plan — UI and Presentation

**Status:** COMPLETE — pending user gate review (2026-12-18). Tasks P6-01…P6-07 map to `docs/ROADMAP.md` §Phase 6, `docs/UI_UX_SPEC.md`, `docs/AUDIO_VFX_PLAN.md`, `docs/ART_PRODUCTION_PLAN.md`, `docs/GDD.md` §4, §10–11, and `docs/ACCEPTANCE_CRITERIA.md` AC-18…AC-20, AC-29. All tasks are complete for the headless-verifiable scope; exact results, headless-only benchmark numbers, review findings, and unverified device/display/audio/live-world items are recorded in `docs/PHASE_6_REPORT.md`.

## Objectives

Deliver the 1.0 UI/UX, input, localization, audio, VFX, weather/lighting presentation, and asset manifest pipeline in the headless-verifiable scope. Real display rendering, physical touch/controller hardware, and audio output loudness remain device checks for Phases 7–8 and are reported honestly as unverified.

## Tasks

| ID | Task | Owner(s) | Depends on | Deliverable / acceptance |
| --- | --- | --- | --- | --- |
| P6-01 | Settings, App shell & quality tiers | Gameplay Programmer | Phase 5 `(ok)` | Expanded `SettingsStore` (video/audio/controls/accessibility/language/gameplay), `App` autoload (last of 5), quality-tier resolution, live application, safe-area/UI-scale plumbing |
| P6-02 | Localization & fonts (EN/TH) | UI Programmer + Content | P6-01 | Original `en`/`th` JSON catalogs covering every content/UI key, `LocalizationService`, OFL Silkscreen + Sarabun fonts with Thai glyph coverage, validator missing-key check |
| P6-03 | Asset manifest, original placeholder art/audio/VFX | Art/Audio + Technical | P6-01 | `game/assets/art_manifest.json`, license registry updates, generated original pixel UI/icons/tiles/VFX/parallax/sprite sheets and WAV SFX/music/ambience, manifest reference validation |
| P6-04 | Input router, rebinding & touch controls | Input/UI Programmer | P6-01 | Keyboard/mouse, controller, touch mapped to `InputIntent`; rebind capture/conflict/reset/persist; hold/toggle and aim modes; `TouchLayout` safe-area/48 px-target responsive controls |
| P6-05 | Audio & presentation directors | Audio/Graphics Programmer | P6-03 | `AudioDirector` buses/pools/crossfade/background pause/captions; `PresentationDirector` quality-tier particle/light budgets, weather/day-night tint, VFX pooling, screen-shake/damage-number/flashing toggles, animation clip selection |
| P6-06 | UI screens & screen flow | UI Programmer | P6-01…P6-05 | Main menu, world setup, slot list, recovery, settings, HUD, pause, inventory/equipment/crafting/chest, trade, quest log/map/notice board, NPC dialogue/housing, death overlay, help/tutorial, touch overlay; `GameSession` save/load flow; headless PC/Android layout tests |
| P6-07 | Verification, budgets & Phase 6 gate | QA + Reviewer + Lead | P6-01…P6-06 | Headless UI flow/layout/input/accessibility/localization/audio/VFX tests, validator manifest/localization checks, benchmark measurements, `docs/PHASE_6_REPORT.md`, status/changelog/docs, independent read-only review, commit/push, Thai gate report asking `(ok)` |

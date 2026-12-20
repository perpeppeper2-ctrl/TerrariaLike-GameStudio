# Release Notes — DRAFT (NOT PUBLISHED)

> **DRAFT — DO NOT PUBLISH.** This file is a template for a future GitHub release. No tag, release, installer, or store listing exists. Publishing requires cleared blockers in `docs/RELEASE_CHECKLIST.md` and explicit user approval.

## Version

`v1.0.0` (planned) — current project version is `0.3.0` pre-release.

## Summary

An original 2D pixel-art sandbox survival, crafting, building, exploration, and action RPG for PC and Android. This release candidate contains the verified headless systems and content dataset described below; it is **not** a finished game and has **no verified or published release build yet**.

## Included (headless-verified)

- Deterministic seeded world generation (Standard 2048×512 / Large 4096×768), 5 biomes, caves, liquids, structures, skyreach islets, boss arenas.
- Chunk streaming (load 3 / unload 5), tile/wall mining and placement with tool-tier gating, dirty-chunk persistence.
- Inventory/hotbar/equipment, crafting with station proximity, combat/statuses/hazards, enemies/loot, progression/skills/respec.
- Complete 1.0 content dataset: 42 tiles, 4 walls, 141 items, 99 recipes, 15 statuses, 18 skills, 20 enemies, 5 bosses, 6 NPCs, 17 quests, 4 crops, 6 fish, 25 loot tables.
- Headless UI/session flow, English/Thai catalogs (1116 keys each), settings/accessibility, input abstraction, audio/presentation policy.
- 4-slot local save system with atomic rotation, 2 backups, corruption recovery, and v0→v1 migration.
- Live `WorldRuntime` scene wiring for streamed terrain, player/camera binding, interaction, and save/load persistence (headless only).
- 140 headless tests / 548,593 assertions / 29 files; content, traceability, benchmark, soak, and boot-smoke checks pass.

## Not included / not verified

- **No verified or published PC/Android build.** Local unpublished artifacts exist under gitignored `dist/` (Linux/Windows template + PCK; signed Android APK; hashes in `docs/RELEASE_PREP_REPORT.md` §2.2). The Android APK has not been installed or launched on a device, the Windows build has not been executed, AAB is not built, and the package ID (`com.example.terrarialikegamestudio`) and launcher icon (Godot default) are still placeholders.
- **462 of 464 manifest assets are placeholders**, not final art/audio. Two OFL fonts (Silkscreen, Sarabun) are final.
- No real display/GPU rendering, physical input, audio output, Thai typography, thermal/battery, or device verification.
- Live combat/enemies/bosses, NPC schedules, crops/fishing, chest seeding, and the creative palette are not wired into the live world yet.
- Thai text is project-drafted and awaits native-speaker review.
- No multiplayer, cloud saves, or online services (deferred per ADR-0006).

## Upgrade / save compatibility

- Save format v1 with v0→v1 migration; loading resets the housing anchor to the player tile (not persisted).
- No public release exists yet, so no user migration path is promised before 1.0.

## Checksums

To be filled only from verified, approved release artifacts. Do not fabricate. Local non-release artifacts and their SHA-256 values are recorded in `docs/RELEASE_PREP_REPORT.md` §2.2.

## Known issues

See `docs/KNOWN_ISSUES.md` and `docs/RELEASE_CHECKLIST.md`.

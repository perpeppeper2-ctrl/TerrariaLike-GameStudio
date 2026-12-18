# UI/UX, Input, Accessibility, and Localization Specification — 1.0

**Status:** Phase 1 design approved at the Phase 1 gate (2026-12-16). **Phase 6 implementation note (2026-12-18):** headless UI/session screens, settings/App shell, localization catalogs/fonts, input bindings/modes, touch layout, audio/presentation state and tests now exist (`game/ui/*.gd`, `game/core/{app,localization_service,settings_store}.gd`, `game/player/input/{input_bindings,touch_layout,input_router}.gd`, `game/audio/audio_director.gd`, `game/presentation/presentation_director.gd`; evidence in `docs/PHASE_6_REPORT.md`). Only headless Control/state/layout tests and intent mapping are verified: no real display/rendering, physical input hardware, Thai typography rendering, or live-world scene integration has been visually/device verified; those remain Phase 7–8 manual/device checks. Earlier Phase 2 binding inspection notes below are superseded by the Phase 6 automated binding/layout tests.

## 1. Design principles

- **Playable first:** the world is visible at logical 640×360; HUD and touch controls never cover the player, aim direction, or boss telegraphs when avoidable.
- **Readable pixel UI:** original pixel-art icons/panels with sharp integer scaling, high-contrast text, no blur; consistent with `docs/ART_BIBLE.md`.
- **Device-neutral gameplay input:** all gameplay reads an `InputIntent` produced by `InputRouter` (ADR-0005); keyboard/mouse, controller, and touch are equal citizens.
- **Mouse/touch/keyboard/controller complete:** every screen and gameplay action is reachable without a mouse and without touch.
- **Pause-safe single-player:** pause, inventory, crafting, chest, trade, quest, map, and settings screens pause simulation in Survival while the HUD/screen overlays remain on the always-processing UI layer. No timers advance while paused.
- **No dead ends:** every error (invalid save, full inventory, invalid house, missing station) explains what happened and what to do next.
- **No hard-coded user-facing text:** all text uses translation keys; English and Thai are complete in 1.0.

## 2. Screen flow

```text
Boot (ContentDB validation, settings load)
  └─ Main Menu
       ├─ Continue (latest valid slot) ───────────────┐
       ├─ Play / Load Slots ── slot list ── Load ─────┤
       │        ├─ New World ── mode, size, seed ─────┤
       │        └─ Recover Backup (only when needed) ─┤
       ├─ Settings ── Video / Audio / Controls / Accessibility / Language ── back
       └─ Quit

In-Game (HUD)
  ├─ Pause Menu ── Resume / Save / Settings / Save & Quit to Menu
  ├─ Inventory & Equipment ── crafting tab (station-aware) ── chest (when open)
  ├─ Map & Quest Log ── notice board (when near a board)
  ├─ NPC Dialogue / Trade ── housing assignment dialog
  └─ Death overlay ── respawn countdown/button (Survival only; not in Creative)
```

- **New World:** choose mode (Survival Adventure / Creative; explained in one line each), size (Standard default / Large; warns about memory/time), and seed (text field with default random value). Starting a world validates content first and shows a loading state until the spawn area is ready.
- **Slot list:** shows slot number, mode badge, world size/seed, day/play time, last-saved time, and integrity status (`ok`, `recoverable backup`, `corrupt`, `incompatible version`). Delete requires a typed/held confirmation dialog and never deletes other slots; defaults to Cancel.
- **Recovery dialog:** when `main` fails validation, list valid `backup_1`/`backup_2` candidates with timestamps and an explicit **Restore** action; the corrupt main is preserved. Never auto-create a new world over a failed slot.
- **Save indicator:** subtle icon/status in pause/menu; saving never blocks gameplay visibly except snapshot capture. Failure shows a persistent, non-dismissable-until-acknowledged error and keeps the prior save intact.
- **First-time guidance:** no forced tutorial. Contextual hint cards (movement, mining, crafting, housing, danger) appear once, can be dismissed, and are replayable in Settings; survival basics are also in a Help/Controls screen.

## 3. HUD (logical 640×360)

| Element | Placement | Rules |
| --- | --- | --- |
| Health / Stamina / Mana | Top-left cluster | Numeric bars + icon; flashes on change; values remain legible at UI scale 80–150% |
| Status effects | Below bars | Icon + remaining time on focus/hover; color is never the only signal (shape/icon + label) |
| Buff/debuff tray | Top-left under stats | Meal buff single slot; hazard immunity separately shown |
| Hotbar (10 slots) | Bottom-center above safe area | Mirrors inventory slots 1–10; shows item icon, stack count, durability is not in 1.0; selected slot highlight; disabled during pause |
| Boss bar | Top-center | Name, phase pips, health; appears only during an active boss fight |
| Quest tracker | Top-right (collapsible) | Current main objective + optional tracked side/notice objective; never covers touch controls |
| Touch controls | Left thumb zone (movement) and right thumb zone (actions) | Shown only when touch was the last input; sized/repositioned by user; alpha slider |
| Interaction prompt | Near player | Context action icon + key/touch hint (mine, chop, talk, open, craft, sleep, till, harvest) |
| Contextual toast | Above hotbar | Crafting result, pickup blocked, invalid house reason, weather warning cue |
| Damage numbers | World-space near hit | Can be disabled; color-plus-shape/outline; never obscures telegraphs |
| Save / autosave | Small corner icon | Non-intrusive; explicit error state |

- Map (`M` / map button): explored world map with player marker, discovered shrines/landmarks, housed NPCs, and death marker; no real-time enemy tracking.
- Inventory screen: 10-column × 4-row grid showing 40 slots (first 10 slots marked as hotbar), equipment 5 slots with stat summary, sorting is not in 1.0. Drag/drop, tap/click move, quick-move, and split-stack flows must preserve item counts; full inventory never destroys overflow (drops at player feet only after explicit drop action).
- Crafting panel: recipe list filtered by category and "craftable now"; shows required station, missing ingredients (silhouette + count), output, and count selector; craft button disabled with reason when not craftable; station proximity indicator. Multi-craft only executes if every output fits; otherwise atomic failure message.
- Chest/container screen: 20-slot chest beside player inventory; transfers validate and are atomic; shift-quick-move fills the target container then remaining inventory.
- Trade screen: buy/sell tabs with fixed prices, daily stock, and sell value preview; invalid/unsellable items are disabled with a reason; the confirm button applies the trade atomically with a result toast and no hidden fees.
- Quest log: main/side/notice tabs, objective progress, rewards preview, tracked quest toggle.
- Housing assignment: choose a valid room from detected valid rooms near the NPC; if none, show a checklist of missing requirements (enclosure, walls, door, light, table, chair, size, reachability). NPCs are never silently placed in invalid rooms.

## 4. InputIntent and device bindings (ADR-0005)

`InputRouter` converts raw device input into an `InputIntent` snapshot consumed only on gameplay ticks. Settings can rebind keyboard keys and controller buttons; touch layout positions/sizes persist. Defaults below are implemented in `project.godot`; Phase 6 binding/input tests cover validation, conflict rejection, reset, and live intent routing.

| Intent | Keyboard / mouse | Controller | Touch |
| --- | --- | --- | --- |
| Move left/right | A / D or Left / Right | Left stick | Left virtual stick or two-button pad (selectable) |
| Jump | Space or W / Up | South face button | Jump button |
| Primary action (mine/attack/use tool) | Left mouse / J | Right trigger or West face button | Primary button (hold/toggle option) |
| Secondary action | Right mouse / K | Left trigger | Secondary button |
| Interact (harvest, open, talk, sleep, till) | E / F | North face button | Interact prompt/button |
| Dash / dodge | Shift / L | East face button | Dash button |
| Skill 1 | Q | Left bumper | Skill 1 button |
| Skill 2 | R | Right bumper | Skill 2 button |
| Hotbar select | 1–0 or mouse wheel | D-pad up/down cycles slots | Tap hotbar slot |
| Inventory | Tab or I | Select/Back button | Bag button |
| Map | M | View/Share button | Map button in pause/bag |
| Pause | Esc | Start/Menu button | Pause button |
| Pointer aim (mouse/touch) | Mouse cursor | Right-stick aim direction | Drag on world / aim reticle |

- Hotbar keys `1–0` map directly to slots 1–10; `hotbar_prev`/`hotbar_next` (default mouse wheel / controller D-pad) emit a ±1 cycle delta applied modulo the 10 hotbar slots, and a direct slot selection wins if both arrive in one poll. `Q`/`R` are skill 1/2 to avoid conflict. Rebinding rejects duplicate or out-of-range bindings and allows reset-to-default. Persisted/rebound bindings must name one of the 24 actions: keyboard keys `code` 1..0x7FFFFFFF, mouse buttons 1..5, or controller buttons 0..41.
- `InputIntent` fields: `move_x: float -1..1`, `jump_pressed`, `jump_held`, `primary_pressed`, `primary_held`, `secondary_pressed`, `secondary_held`, `interact_pressed`, `dash_pressed`, `skill_1_pressed`, `skill_2_pressed`, `hotbar_select: int` (0–9 or -1), `hotbar_delta: int` (-1/0/+1 cycle step), `inventory_pressed`, `map_pressed`, `pause_pressed`, `aim_pointer: Vector2?` (world position when pointer aim is active), and `aim_axis: Vector2` (right stick when active).
- UI screens consume Godot UI events directly and never use gameplay `InputIntent`.
- Touch: multi-touch, hold-to-repeat where appropriate, 48 dp-equivalent minimum touch targets (validated on device), no required simultaneous three-finger gestures, no controls inside system gesture/cutout zones. Users can toggle button size, alpha, and left/right-handed movement pad placement. Custom normalized positions are clamped to the safe area; a custom position that would overlap another control is rolled back to the default layout and counted in `custom_rejected` so controls never overlap.
- Controller: prompts display the device-appropriate glyph/label; controller hot-plug detection updates prompts without pausing unfairly.

## 5. Settings and persistence

Stored by `SettingsStore` in `user://settings.cfg` (versioned; safe defaults on missing/invalid entries; never stored in save slots).

| Group | Settings |
| --- | --- |
| Video | Window mode (windowed/borderless/fullscreen), resolution (PC), VSync, UI scale 80–150%, quality tier (Auto/High/Medium/Low), screen-shake (On/Reduced/Off), damage numbers (On/Off), touch button size/alpha |
| Audio | Master, Music, Ambience, SFX, UI volume sliders; pause audio on background (default on for Android) |
| Controls | Keyboard/mouse bindings, controller bindings, hold vs toggle for primary action, aim mode (cursor/stick direction/touch drag), touch layout editor, reset defaults |
| Accessibility | High-contrast HUD/UI option, colorblind-safe cues (always on by default, option to strengthen), captions/subtitles for key audio cues, vibration On/Off, flashing reduction (disable rapid flashes), touch layout options |
| Language | English / ไทย; applies immediately to UI; fallback English for missing keys with a development-time error (CI blocks missing `en`/`th` keys for 1.0 content) |
| Gameplay | Confirm-on-delete toggle, tutorial hints replay |

- Settings changes apply immediately where safe (volume, UI scale preview, language, accessibility) and are saved atomically on change/exit. Invalid config values fall back to defaults with a logged warning, never a crash.
- HUD scale and touch controls reflow on window resize, orientation/aspect changes, and display safe-area changes (notches/cutouts via `DisplayServer.get_display_safe_area`).

## 6. Accessibility requirements (testable)

1. UI/text scale 80–150% without clipped critical controls or text on 640×360 logical view and common phone aspect ratios.
2. Keyboard-only, controller-only, mouse-only, and touch-only paths exist for all screens/gameplay actions; verified by Phase 6 checklist.
3. Color is never the sole carrier of meaning: hazards, status effects, boss telegraphs, rarity, and map markers pair color with icon, shape, pattern, or text.
4. Screen shake can be disabled/reduced; damage numbers can be hidden; rapid flashing is avoided or limited (no more than 3 flashes per second in any VFX).
5. Captions/subtitles are provided for gameplay-critical audio cues (boss telegraphs, weather warnings, low health/status ticks) and can be toggled.
6. Vibration is optional and off-switchable; no gameplay advantage depends on vibration.
7. Hold/toggle alternatives exist for primary action (mining/attack); touch layouts are user-adjustable with generous hit areas.
8. Pause is always reachable in gameplay; pause/settings remain usable with one hand on touch.

## 7. Localization (English + Thai)

- All player-visible strings (UI labels, item/enemy/boss/NPC names, descriptions, dialogue, quest text, dialogue barks, tutorial hints, error messages, accessibility captions) use translation keys stored in `game/assets/localization/strings.en.translation`-equivalent source tables (exact Godot import format chosen in Phase 2/6).
- 1.0 ships complete `en` and `th` coverage for every key referenced by code/content; CI content validation fails on missing keys.
- Fonts must cover Thai glyphs with correct tone marks/vowel positioning and Latin text: choose an OFL or otherwise redistributable font pair (pixel-style Latin + Thai-compatible font) and record license/coverage in `docs/ASSET_LICENSES.md` before use. **Phase 6:** OFL Silkscreen (Latin pixel) + Sarabun (Thai+Latin) are recorded/committed with their OFL texts and selected by `GameUI` for `en`/`th`; automated tests assert font selection and key completeness, but rendered Thai glyph shaping/tone-mark positioning and layout expansion still require visual/device review.
- Layout must handle Thai string expansion (typically wider/longer than English): buttons, tabs, and tooltips wrap or expand without clipping; test with longest expected strings at minimum/maximum UI scale.
- Translate meaning, not word-for-word, for original names/titles; keep proper names consistent with the glossary. No external IP terms.

## 8. UI/UX verification (Phase 6/8)

- Screen-flow integration tests for menu → new world → play → pause → save → quit → load → resume.
- Touch layout checks on phone aspect ratios/safe areas; touch target sizes; multi-touch; orientation change during menu and gameplay.
- Controller/keyboard rebinding persistence and conflict handling; controller disconnect/reconnect.
- Accessibility checklist executed and recorded; Thai/English screenshot review at 80%, 100%, 150% UI scale.
- No claim of device support until Phase 8 install/run tests are recorded.

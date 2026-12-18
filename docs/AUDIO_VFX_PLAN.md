# Audio and VFX Plan — 1.0

**Status:** Phase 1 plan approved at the Phase 1 gate (2026-12-16). **Phase 6 implementation note (2026-12-18):** `AudioDirector` and `PresentationDirector` exist as headless-testable state/policy modules, the asset manifest contains 464 entries (119 SFX, 11 music, 12 ambience, 40 VFX, 5 parallax, 32 sprites, 228 icons, 14 UI panels, 1 tileset, 2 OFL fonts) with 462 generated placeholders, and budget/caption/pause/accessibility policy tests pass (`docs/PHASE_6_REPORT.md`). Headless budget enforcement and state timings are recorded there; **no audio was played/heard and no GPU/VFX rendering, loudness, loop quality, or device performance was measured.**

## 1. Identity and rules

- All music, ambience, sound effects, and VFX are **original**; no melodies, samples, sound-alikes, or effects copied from another game. Reference material may guide mood only and is never committed.
- Every audio/VFX file is tracked in `docs/ASSET_LICENSES.md` and the asset manifest (see `docs/ART_PRODUCTION_PLAN.md`) with source/author/license/proof before commit.
- Placeholder audio/VFX (silent or clearly labeled temporary files) is allowed only during development; every placeholder is tracked and replaced before release.
- Telegraph and hazard cues are **gameplay-critical**: they must remain readable under weather/particles/combat noise and must not rely on color alone. VFX never hides hitboxes, player position, or boss telegraph shapes.
- Accessibility: captions/subtitles cover critical audio cues; screen-shake, damage numbers, and vibration can be disabled; avoid rapid flashing (no more than 3 flashes/s in any effect).

## 2. Audio buses and mixing

Buses: `Master` → `Music`, `Ambience`, `SFX`, `UI`. Volume sliders in Settings (`docs/UI_UX_SPEC.md`); defaults tuned so gameplay SFX are audible over music/ambience.

- SFX voices (pooled, round-robin, no per-shot node allocation after warmup): **16 desktop, 12 Android high/medium, 8 Android low**.
- Music: one authored loop + crossfade between biome/boss states; no layering more tracks than budgeted. Ambience: at most 2 simultaneous looped layers (weather + biome) plus one-shot accents.
- All loops (music/ambience) are seamless and verified in-engine; one-shots are short and trimmed; normalize levels to avoid clipping when music, ambience, and SFX play together.
- Android: pause/mute audio on app background per Settings; no audio work in worker/background state; quitting/backgrounding releases or pauses voices cleanly.

## 3. Music and ambience list

| Cue ID | Type | When | Notes |
| --- | --- | --- | --- |
| `music.menu` | Music loop | Main menu/world select | Calm, inviting original theme |
| `music.biome.verdant` | Music loop | Verdant Woods | Warm/acoustic-leaning palette |
| `music.biome.sunscar` | Music loop | Sunscar Desert | Dry, rhythmic, bright pulse |
| `music.biome.frostpeak` | Music loop | Frostpeak Range | Crisp, airy, sparse |
| `music.biome.cinder` | Music loop | Cinder Peaks | Low, driving, volcanic tension |
| `music.biome.hollow` | Music loop | Hollow Deep | Deep, mysterious, crystalline motifs |
| `music.boss.grovetusk` | Music loop | Grovetusk fight | Energetic, readable pulse; stops/fades on victory/death |
| `music.boss.sirocco` | Music loop | Sirocco fight | Fast, shifting rhythm |
| `music.boss.rimewarden` | Music loop | Rimewarden Colossus fight | Heavy, icy ostinato |
| `music.boss.cinderhorn` | Music loop | Cinderhorn Magmaw fight | Percussive, fiery |
| `music.boss.aurelith` | Music loop | Aurelith fight | Finale motif; phase intensity may change via arrangement or filter only within budget |
| `amb.biome.*` | Ambience loops (5) | Each biome | Wind, forest, cavern, lava rumble, crystal hum |
| `amb.weather.*` | Ambience loops (5) | Rain, sandstorm, snowfall, blizzard, ashfall | Mixed over biome ambience; weather cue warning SFX precedes change |
| `amb.cave.drip` | Ambience loop/accents | Underground | Drips/echoes; accents at low rate |
| `amb.sky` | Ambience loop | Sky band | High airy wind/layer |

Music/ambience are generated/recorded as original project works or licensed tracks with recorded terms. A track not yet composed/recorded is not counted as existing.

## 4. SFX list (minimum)

| Group | Required cues (examples) | Notes |
| --- | --- | --- |
| Player movement | jump, land (light/heavy), footstep per surface family (grass, sand, snow, stone/ash, wood, liquid swim), hurt, death, dash, splash, respawn | Footsteps rate-limited; pitch variation deterministic per surface/tick to avoid machine-gun feel |
| Tools/blocks | pickaxe hit, axe chop, hammer hit, block break (stone/wood/soft), block place, wall place/break, till soil, harvest, seed plant, tree fall (optional if trees are tile-based; only if implemented) | Must match tool tier/material family where cheap to do; no fake "tier 5" cue without content |
| Combat | swing whoosh light/heavy, bow/crossbow shot, magic cast/hit, projectile hit, melee hit flesh/armor, enemy hurt, enemy death, boss hurt, boss death, shield/ward, status tick | Readable timing; attack windup/active/recovery timed from data |
| Items/inventory | pickup, craft success/fail, equip, unequip, consume potion, consume meal, transfer, split, invalid action | UI errors use gentle non-harsh cue |
| World | day/night transition cue, weather warning, weather start/stop (per weather), fire crackle (campfire/torches), chest open/close, door open/close, station use, shrine discovery, quest accept/complete, level up, skill learn, respec | Weather warning cue pairs with a visual cue |
| NPC/trade | talk blip, trade buy/sell, coin/lumen, housing valid/invalid, notice board refresh | Speech blips vary by NPC voice register (non-verbal) |
| Bosses | per-boss telegraph cues (at least 2 attack telegraphs each), phase transition, arena gate open/close, unique attack cues | Critical cues also have captions; do not rely on audio alone |
| Hazards | chilled tick, scorched tick, drowning alarm, lava sizzle (water+lava), fall/big landing, low-health warning (optional, captioned if present) | Status ticks don't stack into noise |
| UI | focus/accept/cancel, tab/page, slider tick, save success/error, delete confirm | Keep UI audio subtle; respect UI volume bus |

- Every SFX referenced by content/attack/telegraph data must exist in the manifest; validation checks references (Phase 4+ data, Phase 6 manifest).
- SFX files: short, mono where possible for positional/2D simplicity, OGG/WAV as supported by Godot import; streaming/compression choices validated on Android in Phase 8.

## 5. VFX list (minimum)

| Area | Effects | Readability/budget notes |
| --- | --- | --- |
| Player/combat | melee arc/slash, hit spark, enemy hit flash, damage numbers (optional toggle), block particles, knockback dust, dash trail, ward bubble, projectile trails/impacts, skill effects | Pooled; short lifetimes; no full-screen flashes; damage numbers off-switch |
| World/mining | mining chips per material family, block break puff, placement dust, liquid splash/ripple, water+lava steam, torch/campfire glow (light+small embers), lantern glow | Tile edits trigger pooled effects; cap per frame/tick |
| Weather | rain streaks + splash, sandstorm particles/tint, snowfall, blizzard density/tint, ashfall/embers, lightning/screen tint only if implemented | Quality tiers control particle counts/parallax; weather never obscures telegraphs; low tier reduces density |
| Status/hazards | Chilled frost tint/particles, Scorched embers, Weakened marker, Well-Fed subtle aura, Glow light ring, cold/heat immunity indicators | Shape/icon cues support color; avoid constant heavy overlays |
| Enemies/bosses | per-enemy attack telegraphs, death pops, boss phase transition, root waves, sand ripple/dash, shockwave, ice shard volley, lava vents, ember rain, spectral slashes/echo afterimages, arena hazard markers | Telegraphs use shape + timing + color; drawn below HUD and above terrain where gameplay requires |
| Environment | biome ambient particles (leaves, sand motes, snowflakes, embers, crystal motes), parallax layers, sky/day-night tint, rain/weather front, fireflies/firefly-like original ambient motes | Density quality-tiered |
| UI/world feedback | pickup sparkle, craft complete, quest/level-up notification, save spinner, discovery ping, waypoint/lore tablet activation | Subtle; UI respects reduced-motion/flashing options |

## 6. Budgets and quality tiers

| Budget | Desktop high | Android high/medium | Android low |
| --- | --- | --- | --- |
| Active particles | ≤ 400 | ≤ 250 | ≤ 80 |
| Active 2D lights | ≤ 48 | ≤ 24 | ≤ 12 |
| SFX voices | 16 | 12 | 8 |
| Weather particle multiplier | 1.0 | 0.75 / 0.5 (high/medium) | 0.25 |
| Parallax background layers | full authored layers | reduced per tier | minimal/farthest only |

- Quality tiers change particle density, light count, parallax layers, render scale (if needed), and weather visuals only; gameplay timing/ranges/damage/telegraph **timing** stay identical across tiers. Telegraph shape/timing must remain readable even on low tier.
- Pooling: particles, projectiles, damage numbers, and SFX players are pre-allocated/reused; no per-shot node creation in hot paths. VFX events are budgeted per tick with a hard active-particle cap that includes critical events: decoration/dust is evicted first, then the oldest critical event is evicted if needed; an event larger than the remaining budget is rejected with `reason: "particle_budget"` (rejected criticals increment `dropped_critical_count`); weather ambient particles are clamped to the remaining budget after active VFX.
- All budgets are **targets to measure** in Phase 7/8, not measured results. Phase 6 records headless state timings and confirms hard budget enforcement (particles 400/250/80 including critical VFX, lights 48/24/12, weather 1.0/0.75/0.5/0.25, SFX voices 16/12/8), not rendering/audio-device performance.

## 7. Captions/subtitles for critical cues

- Captions are provided for: weather warnings/transitions, boss attack telegraphs and phase changes, low-health/drowning warnings (if audio cue present), shrine/boss discovery, and other critical gameplay audio designated in data (`caption_key` on telegraph/weather).
- Captions appear near the HUD bottom/center by default, stack-bound, short, localized in `en` and `th`, and can be toggled in Accessibility settings. Captions supplement—not replace—visual telegraphs. Repeating the same caption key refreshes its TTL and moves it newest instead of adding a duplicate entry or re-emitting `caption_added`; the visible list stays capped at 3 (oldest evicted first).

## 8. Phase mapping and verification

| Phase | Work | Evidence required |
| --- | --- | --- |
| 2 | Audio bus skeleton, placeholder beeps only if needed for smoke tests, pool API, settings volume wiring | Smoke test; placeholders labeled |
| 3–4 | Core SFX/VFX for implemented mechanics only (movement, mining/placing, combat, save/UI feedback) | Every implemented action has cue; pooled playback verified |
| 5 | Biome ambience, weather VFX/audio, enemy/boss cues, hazards, statuses | Content manifest references complete for Phase 5 content |
| 6 | Music integration, UI/accessibility sounds, captions, settings/quality tiers | UI/audio flow tests; caption and toggle verification |
| 7 | Clipping/loop/level checks, particle/light/voice budget measurements, mobile perf tuning, placeholder audit | Recorded measurements per device/build; no placeholders left |
| 8 | Android lifecycle audio pause/resume, device audio output/performance check | Device test record |
| 9 | License/provenance audit and final manifest consistency | Registry and manifest checks pass |

## 9. Open audio/VFX decisions (later phases)

- Exact composition/production method (original composition/recording vs licensed/AI-assisted with documented rights) and author credit.
- Final audio formats/compression settings validated on Android.
- Exact frame counts and shaders for VFX, frozen alongside Phase 4–6 data/art manifests.
- Whether dynamic music layers are kept or a simpler single-loop-per-context approach is used, based on Phase 7 performance measurements.

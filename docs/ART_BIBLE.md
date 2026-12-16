# Art Bible — Original Pixel-Art Visual Identity

**Status:** Phase 1 direction baseline approved at the Phase 1 gate (2026-12-16). Phase 2 added only one placeholder tileset (`game/assets/tilesets/PLACEHOLDER_tileset.png`); no production art assets exist yet. Concept/reference images shared in chat are guidance only and must not be committed as game assets unless their origin and license are documented.

## 1. Identity

**Original 2D Pixel-Art Sandbox Fantasy Adventure.** Warm, bright, inviting, and full of discovery in safe areas; mysterious, dark, or epic in dungeons and dangerous realms. Never imitate recognizable sprites, UI, characters, or scenes from Terraria, Minecraft, or any other game.

### Style rules

- Clear pixel grid, clean silhouette edges, deliberate shading; no blurry upscaling or mixed pixel densities.
- Readable on a phone screen: player, enemies, hazards, interactables, and loot must stand out from the background.
- Palette families per biome; limited hue count per asset; lighting from lava/crystals/magic is local and purposeful.
- Layers: foreground (optional silhouettes), gameplay plane, midground decoration, parallax background, ambient FX. Gameplay readability always wins over decoration.
- Restraint: particles, fog, weather, and glow must not hide hitboxes or telegraphs.

## 2. Color and biome language

| Area | Palette / mood | Visual cues |
| --- | --- | --- |
| Forest / meadow | layered greens, warm sunlight | leafy canopies, wooden details, soft daylight |
| Desert | gold, orange, cool shadows | sandstone, dry scrub, heat haze sparingly |
| Snow / mountain | pale blue, white, cool light | snow caps, ice, crisp shadows |
| Volcanic / hell | deep purple, red, orange, lava glow | basalt, embers, dangerous bright accents |
| Cave / mine | dark neutral tones, glowing ore accents | lantern pools, crystal/ore points of interest |
| Ocean / underwater | blue/teal depth layers, filtered light | coral, bubbles, silhouettes in depth haze — **post-1.0 backlog, not in 1.0** |
| Sky islands | saturated sky blue, bright clouds, fantasy accents | floating land, waterfalls, airy parallax |
| Space / alien worlds | dark starfields, planetary colors | stars, rings, distant worlds, alien flora — **post-1.0 backlog, not in 1.0** |
| Ancient / ruins | weathered stone, moss, faded murals | fragmentary carvings, broken geometry — **post-1.0 backlog, not in 1.0** |

## 3. Character and creature design

- Player: readable base silhouette, expressive pixel face, visible equipment slots, palette/customization options. Frame baseline proposal: 32×48 px per frame, pivot bottom-center; verify readability and adjust in Phase 2 before production.
- Equipment on character: each armor tier and weapon class has a recognizable visual change; no pay-to-win or readability-breaking cosmetics.
- Enemies: silhouette and posture communicate behavior (heavy, fast, ranged, flying, armored). Danger level increases through shape/color/effects, not only raw bulk.
- Bosses: large, unmistakable silhouette; attack telegraphs and phase changes readable at mobile size; animations reflect attack windup, active, recovery. No boss is final until tested in actual gameplay.
- NPCs: profession and personality visible in clothing, posture, and props; walk/idle/work animations per activity.
- Pets/mounts (post-1.0 backlog, not in 1.0): if later added, distinct shape and movement language; never confused with enemies.

## 4. Animation standard

- Required player states: Idle, Walk, Run, Jump, Fall, Land, Attack, Use/Interact, Hurt, Death, Swim (as systems require).
- Required creature states: Idle, Move, Attack/Telegraph, Hurt, Death; special states per behavior.
- Attack timing must map to combat design: startup, active frames, recovery. Hitboxes are gameplay data, not guessed from art bounds.
- Frame rates: propose 8–12 fps for pixel animation, adjusted per action; document actual frame counts in each sheet's metadata.
- Every spritesheet needs: frame size, grid rows/columns, frame count per animation, loop flag, pivot/origin, facing convention, collision/hurtbox notes, transparent background.

## 5. Asset categories and formats

- **Sprites:** PNG with transparency, power-of-two or documented atlas layout; one entity per sheet.
- **Tilesets:** 16×16 px tiles baseline; autotile/neighbor rules documented; seamless edges for dirt, stone, wood, water, lava, plants, constructed blocks.
- **Backgrounds:** layered PNG/WebP with documented loop/parallax speeds and safe gameplay contrast.
- **UI:** consistent icon family; readable at small sizes; 9-slice panels where scalable; normal/hover/pressed/disabled states; touch-friendly hit areas (minimum 48 dp-equivalent touch targets on Android, validated in Phase 6).
- **VFX:** loopable/single-shot sheets or shader-driven where efficient; additive/alpha blend noted; frame budget avoids overdraw on mobile.
- **Fonts:** OFL or otherwise redistributable pixel font with recorded license; fallback font; test Thai and English glyph coverage before localization.

## 6. Naming and organization (planned)

```text
game/assets/
  sprites/player/<name>/
  sprites/enemies/<biome>/<name>/
  sprites/npcs/<profession>/
  tilesets/<biome>/
  backgrounds/<biome>/
  ui/icons/
  ui/panels/
  vfx/
  fonts/
  audio/
```

Use lowercase `snake_case` names with descriptive suffix: `player_idle_sheet.png`, `forest_tileset.png`, `slime_green.png`. Source files (for example `.aseprite`, `.kra`, `.psd`) are kept if available and license-safe; exported runtime files are committed; large source archives use Git LFS only when justified.

## 7. Visual quality control

- Check pixel grid alignment, frame boundaries, missing/clipped pixels, palette consistency, and transparent corners.
- Verify sprites in the actual Godot scene at target resolutions (PC and Android), not only in an image viewer.
- Check readability under biome lighting, day/night, particles, and up to many entities on screen.
- Optimize atlas size and texture memory; avoid one texture per tiny asset.
- Concept art and gameplay mockups are clearly labeled references and never placed in game asset paths.

## 8. Production honesty

- AI/tool limitations must be stated plainly. Do not claim a sprite sheet exists unless the PNG file exists and is imported/verified.
- Placeholder art must be named/labeled as placeholder and tracked until replaced.
- Every asset requires an entry in `docs/ASSET_LICENSES.md` before release.

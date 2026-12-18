#!/usr/bin/env python3
"""Deterministic original placeholder asset generator for Phase 6.

Generates original pixel art (icons, UI 9-slice, VFX sheets, parallax backgrounds,
sprite sheets) and original synthesized WAV audio (SFX/music/ambience) for the
project, then writes game/assets/art_manifest.json and patches icon_ref fields on
item/status resources. All output is project-original development art/audio
(manifest status "placeholder", license MIT project); nothing is copied from
other games. Run from the repository root:
  python3 tools/generate_phase6_assets.py
"""
from __future__ import annotations

import hashlib
import json
import math
import os
import re
import struct
import wave
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
DATA = GAME / "data"
ASSETS = GAME / "assets"

PALETTE = {
    "ink": (20, 22, 30, 255),
    "paper": (232, 226, 204, 255),
    "wood": (128, 86, 52, 255),
    "bark": (86, 56, 34, 255),
    "leaf": (90, 170, 86, 255),
    "stone": (124, 130, 142, 255),
    "iron": (188, 196, 208, 255),
    "gold": (230, 186, 74, 255),
    "sun": (240, 150, 54, 255),
    "frost": (126, 202, 236, 255),
    "fire": (220, 82, 48, 255),
    "arcane": (168, 112, 224, 255),
    "hollow": (102, 208, 188, 255),
    "danger": (214, 58, 66, 255),
    "water": (62, 132, 206, 255),
    "lava": (238, 112, 36, 255),
    "skin": (224, 180, 144, 255),
}

RARITY_TINT = {
    "common": "paper",
    "uncommon": "leaf",
    "rare": "frost",
    "epic": "arcane",
    "legendary": "gold",
}


def hval(text: str, mod: int = 1000000) -> int:
    return int(hashlib.sha256(text.encode()).hexdigest()[:12], 16) % mod


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def parse_field(text: str, name: str) -> str:
    m = re.search(rf'^{name}\s*=\s*"([^"]*)"', text, re.M)
    return m.group(1) if m else ""


def parse_ref(text: str, name: str) -> str:
    m = re.search(rf'^{name}\s*=\s*&"([^"]*)"', text, re.M)
    return m.group(1) if m else ""


def parse_int(text: str, name: str, default: int = 0) -> int:
    m = re.search(rf'^{name}\s*=\s*(-?\d+)', text, re.M)
    return int(m.group(1)) if m else default


def ensure_parent(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)


def save_manifest_entry(assets: dict, asset_id: str, entry: dict) -> None:
    entry = dict(entry)
    entry["asset_id"] = asset_id
    assets[asset_id] = entry


def patch_resource_icon_ref(path: Path, icon_ref: str) -> None:
    text = read_text(path)
    if re.search(r'^icon_ref\s*=', text, re.M):
        text = re.sub(r'^icon_ref\s*=.*$', f'icon_ref = &"{icon_ref}"', text, flags=re.M)
    else:
        if not text.endswith("\n"):
            text += "\n"
        text += f'icon_ref = &"{icon_ref}"\n'
    path.write_text(text, encoding="utf-8")


# ---------------------------------------------------------------- icon drawing

def draw_item_icon(item_id: str, category: str, rarity: str) -> Image.Image:
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    name = item_id.split(".", 1)[-1]
    tint = PALETTE[RARITY_TINT.get(rarity, "paper")]
    ink = PALETTE["ink"]
    if "pickaxe" in name:
        d.line((4, 12, 11, 5), fill=PALETTE["wood"], width=2)
        d.arc((6, 1, 14, 9), 180, 330, fill=tint, width=2)
    elif "axe" in name:
        d.line((5, 12, 11, 6), fill=PALETTE["wood"], width=2)
        d.polygon([(9, 3), (14, 5), (12, 9), (8, 6)], fill=tint, outline=ink)
    elif "hammer" in name:
        d.line((5, 12, 10, 7), fill=PALETTE["wood"], width=2)
        d.rectangle((8, 2, 14, 6), fill=tint, outline=ink)
    elif "rod" in name:
        d.line((3, 13, 12, 4), fill=PALETTE["wood"], width=2)
        d.line((12, 4, 13, 10), fill=PALETTE["frost"], width=1)
    elif category == "weapon":
        if "bow" in name:
            d.arc((3, 2, 13, 14), 270, 90, fill=PALETTE["wood"], width=2)
            d.line((10, 3, 10, 13), fill=PALETTE["paper"], width=1)
            d.line((4, 8, 12, 8), fill=tint, width=1)
        elif "staff" in name or "focus" in name:
            d.line((4, 14, 10, 4), fill=PALETTE["wood"], width=2)
            d.ellipse((8, 1, 14, 7), fill=tint, outline=ink)
        else:
            d.line((4, 12, 11, 5), fill=PALETTE["iron"], width=2)
            d.line((3, 13, 5, 11), fill=PALETTE["bark"], width=2)
            d.rectangle((10, 3, 13, 6), fill=tint, outline=ink)
    elif category == "armor":
        if "helm" in name:
            d.pieslice((3, 2, 13, 14), 180, 360, fill=tint, outline=ink)
            d.rectangle((4, 8, 12, 12), fill=PALETTE["ink"])
        elif "chest" in name or "cuirass" in name or "robe" in name:
            d.polygon([(4, 3), (12, 3), (14, 9), (11, 13), (5, 13), (2, 9)], fill=tint, outline=ink)
            d.line((8, 4, 8, 12), fill=ink)
        else:
            d.polygon([(5, 2), (11, 2), (13, 14), (3, 14)], fill=tint, outline=ink)
            d.line((8, 3, 8, 13), fill=ink)
    elif category == "accessory":
        d.ellipse((3, 4, 13, 12), outline=tint, width=3)
        d.rectangle((6, 1, 10, 4), fill=PALETTE["gold"], outline=ink)
    elif category == "consumable":
        if "potion" in name or "tonic" in name:
            d.rectangle((6, 2, 10, 4), fill=PALETTE["paper"], outline=ink)
            d.ellipse((3, 5, 13, 14), fill=tint, outline=ink)
            d.rectangle((6, 7, 8, 10), fill=PALETTE["paper"])
        else:
            d.ellipse((2, 5, 14, 13), fill=tint, outline=ink)
            d.arc((4, 3, 12, 9), 180, 360, fill=PALETTE["gold"], width=2)
    elif category == "seed":
        for x, y in [(5, 5), (9, 6), (6, 10), (10, 11)]:
            d.ellipse((x, y, x + 3, y + 3), fill=tint, outline=ink)
    elif category == "fish":
        d.ellipse((3, 5, 12, 11), fill=tint, outline=ink)
        d.polygon([(11, 8), (15, 5), (15, 11)], fill=tint, outline=ink)
        d.point((5, 7), fill=PALETTE["ink"])
    elif category == "placeable":
        if "station" in name or any(k in name for k in ["table", "forge", "loom", "altar", "workbench", "campfire", "brazier", "lantern", "torch"]):
            d.rectangle((2, 9, 14, 14), fill=PALETTE["wood"], outline=ink)
            d.rectangle((4, 4, 12, 9), fill=tint, outline=ink)
            if "fire" in name or "torch" in name or "brazier" in name or "lantern" in name:
                d.polygon([(7, 1), (10, 5), (6, 5)], fill=PALETTE["sun"])
        else:
            d.rectangle((2, 3, 13, 13), fill=tint, outline=ink)
            d.line((3, 6, 7, 9), fill=PALETTE["ink"])
            d.line((3, 9, 7, 6), fill=PALETTE["ink"])
    elif category == "tool":
        d.rectangle((3, 10, 12, 13), fill=tint, outline=ink)
    else:
        # material / block / fallback: chunky nugget or block
        d.rectangle((3, 4, 12, 13), fill=tint, outline=ink)
        shade = tuple(max(0, c - 42) for c in tint[:3]) + (255,)
        d.rectangle((4, 9, 11, 12), fill=shade)
        d.point((5, 5), fill=PALETTE["paper"])
    # category corner tick keeps rarity/colour from being the only cue.
    d.point((1, 1), fill=tint)
    return img


def draw_status_icon(status_id: str, tags: list[str]) -> Image.Image:
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    name = status_id.split(".", 1)[-1]
    ink = PALETTE["ink"]
    if "cold" in name or "chilled" in name or "cold" in tags:
        col = PALETTE["frost"]
        d.line((8, 1, 8, 15), fill=col, width=3)
        d.line((2, 5, 14, 11), fill=col, width=2)
        d.line((2, 11, 14, 5), fill=col, width=2)
    elif "scorch" in name or "fire" in tags:
        col = PALETTE["fire"]
        d.polygon([(8, 1), (13, 8), (11, 14), (5, 14), (3, 8)], fill=col, outline=ink)
        d.polygon([(8, 6), (10, 10), (6, 10)], fill=PALETTE["gold"])
    elif "weak" in name:
        col = PALETTE["danger"]
        d.line((4, 3, 12, 13), fill=col, width=3)
        d.line((7, 3, 8, 13), fill=PALETTE["paper"], width=1)
    elif "fed" in name or "meal" in tags:
        col = PALETTE["leaf"]
        d.ellipse((2, 4, 14, 13), fill=col, outline=ink)
        d.arc((4, 2, 12, 9), 200, 340, fill=PALETTE["sun"], width=2)
    elif "glow" in name:
        col = PALETTE["gold"]
        d.ellipse((4, 4, 12, 12), fill=col, outline=ink)
        for a in range(0, 360, 45):
            x = 8 + int(6 * math.cos(math.radians(a)))
            y = 8 + int(6 * math.sin(math.radians(a)))
            d.point((x, y), fill=col)
    elif "immune" in name:
        col = PALETTE["hollow"]
        d.rectangle((3, 3, 13, 13), outline=col, width=2)
        d.line((5, 8, 7, 10), fill=col, width=2)
        d.line((7, 10, 11, 5), fill=col, width=2)
    else:
        col = PALETTE["arcane"]
        d.ellipse((3, 3, 13, 13), outline=col, width=2)
        d.point((8, 8), fill=col)
    return img


UI_ICON_NAMES = [
    "menu", "back", "close", "check", "cancel", "settings", "play", "load", "save", "quit",
    "health", "stamina", "mana", "boss", "quest", "map", "bag", "craft", "equip", "trade",
    "talk", "house", "warning", "info", "error", "success", "search", "sort", "delete", "edit",
    "arrow_left", "arrow_right", "arrow_up", "arrow_down", "tab", "lock", "unlock", "pin", "eye", "eye_off",
    "touch_move", "touch_jump", "touch_primary", "touch_secondary", "touch_interact", "touch_dash", "touch_skill1", "touch_skill2",
    "station_hand", "station_campfire", "weather_clear", "weather_rain", "weather_sandstorm", "weather_snowfall", "weather_blizzard", "weather_ashfall",
    "map_player", "map_npc", "map_shrine", "map_death", "creative", "survival", "caption", "contrast",
    "mouse", "keyboard", "controller", "touch", "language", "audio", "video", "accessibility",
]


def draw_ui_icon(icon_name: str) -> Image.Image:
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = PALETTE["ink"]
    col = PALETTE["paper"]
    accent = PALETTE["gold"]
    n = icon_name
    if n in ("health", "stamina", "mana", "boss"):
        c = {"health": PALETTE["danger"], "stamina": PALETTE["leaf"], "mana": PALETTE["water"], "boss": PALETTE["arcane"]}[n]
        d.ellipse((2, 2, 14, 14), fill=c, outline=ink)
        if n == "health":
            d.rectangle((7, 4, 9, 12), fill=col)
            d.rectangle((4, 7, 12, 9), fill=col)
    elif n.startswith("touch_"):
        d.rectangle((1, 1, 15, 15), outline=accent, width=2)
        d.ellipse((4, 4, 12, 12), outline=col, width=2)
    elif n.startswith("weather_"):
        c = {"weather_clear": PALETTE["gold"], "weather_rain": PALETTE["water"], "weather_sandstorm": PALETTE["sun"],
             "weather_snowfall": PALETTE["frost"], "weather_blizzard": PALETTE["iron"], "weather_ashfall": PALETTE["stone"]}[n.split("_", 1)[0] + "_" + n.split("_", 1)[1]]
        d.rectangle((1, 1, 15, 15), fill=c, outline=ink)
        if n == "weather_clear":
            d.ellipse((4, 4, 12, 12), fill=PALETTE["paper"])
        elif n == "weather_rain":
            for x in (4, 8, 12):
                d.line((x, 4, x - 2, 12), fill=col)
        elif n == "weather_snowfall":
            d.point((4, 4), fill=col); d.point((8, 8), fill=col); d.point((12, 5), fill=col); d.point((5, 12), fill=col)
        elif n == "weather_blizzard":
            for x in (3, 8, 13):
                d.line((x, 3, x, 13), fill=col)
        elif n == "weather_sandstorm":
            for y in (4, 7, 10, 13):
                d.line((2, y, 14, y - 1), fill=ink)
        else:
            for x, y in ((4, 4), (9, 6), (6, 11), (12, 12)):
                d.point((x, y), fill=col)
    elif n.startswith("map_"):
        c = {"map_player": PALETTE["leaf"], "map_npc": PALETTE["gold"], "map_shrine": PALETTE["arcane"], "map_death": PALETTE["danger"]}[n]
        if n == "map_player":
            d.polygon([(8, 2), (13, 13), (8, 10), (3, 13)], fill=c, outline=ink)
        elif n == "map_death":
            d.line((4, 4, 12, 12), fill=c, width=2); d.line((12, 4, 4, 12), fill=c, width=2)
        elif n == "map_shrine":
            d.polygon([(8, 2), (13, 8), (8, 14), (3, 8)], fill=c, outline=ink)
        else:
            d.ellipse((4, 3, 12, 11), fill=c, outline=ink); d.rectangle((5, 11, 11, 14), fill=c, outline=ink)
    elif n in ("check", "success", "play", "arrow_left", "arrow_right", "arrow_up", "arrow_down", "cancel", "close", "back", "delete"):
        glyph = {
            "check": [(3, 8), (6, 11), (13, 4)],
            "success": [(3, 8), (6, 11), (13, 4)],
            "play": [(5, 3), (13, 8), (5, 13)],
            "arrow_left": [(11, 3), (5, 8), (11, 13)],
            "arrow_right": [(5, 3), (11, 8), (5, 13)],
            "arrow_up": [(3, 11), (8, 5), (13, 11)],
            "arrow_down": [(3, 5), (8, 11), (13, 5)],
            "cancel": [(4, 4), (12, 12)],
            "close": [(4, 4), (12, 12)],
            "back": [(11, 3), (5, 8), (11, 13)],
            "delete": [(4, 4), (4, 13), (12, 13), (12, 4)],
        }[n]
        if n in ("cancel", "close"):
            d.line((4, 4, 12, 12), fill=PALETTE["danger"], width=2)
            d.line((12, 4, 4, 12), fill=PALETTE["danger"], width=2)
        else:
            d.line(glyph, fill=accent if n in ("check", "success", "play") else col, width=3)
    elif n in ("warning", "error", "info", "quest", "lock", "unlock", "pin", "settings", "search", "save", "load", "map", "bag", "craft", "trade", "talk", "house", "menu", "health", "eye", "eye_off", "creative", "survival", "caption", "contrast", "language", "audio", "video", "accessibility", "keyboard", "mouse", "controller", "touch", "sort", "tab", "edit"):
        glyph_col = accent
        if n == "warning":
            d.polygon([(8, 2), (14, 13), (2, 13)], outline=glyph_col)
            d.line((8, 6, 8, 9), fill=glyph_col); d.point((8, 11), fill=glyph_col)
            glyph_col = accent
        elif n == "error":
            d.ellipse((2, 2, 14, 14), outline=PALETTE["danger"])
            d.line((5, 5, 11, 11), fill=PALETTE["danger"], width=2)
            d.line((11, 5, 5, 11), fill=PALETTE["danger"], width=2)
        else:
            d.rectangle((2, 3, 13, 12), outline=glyph_col)
            # deterministic interior pattern differentiates each icon shape.
            seed = hval("ui_" + n, 4)
            for i in range(4):
                if (seed >> i) & 1:
                    d.rectangle((4 + i * 2, 5, 5 + i * 2, 6), fill=glyph_col)
            d.rectangle((5, 8, 10 - (hval(n, 3)), 10), fill=col)
    else:
        c = tuple(PALETTE["arcane"][:3]) + (255,)
        d.rectangle((2, 2, 13, 13), outline=c)
        d.line((4, 4, 11, 11), fill=c)
    return img


def draw_panel(w: int, h: int, fill: tuple, border: tuple, corner: int = 3) -> Image.Image:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, w - 1, h - 1), fill=fill)
    d.rectangle((0, 0, w - 1, h - 1), outline=border)
    d.rectangle((1, 1, w - 2, h - 2), outline=tuple(max(0, c - 18) for c in fill[:3]) + (255,))
    # cut corners for a pixel 9-slice silhouette
    for cx, cy in ((0, 0), (w - corner, 0), (0, h - corner), (w - corner, h - corner)):
        d.rectangle((cx, cy, cx + corner - 1, cy + corner - 1), fill=(0, 0, 0, 0))
    return img


# ------------------------------------------------------------------ audio wave

def synth_sfx(name: str, duration: float, bus: str) -> list[int]:
    rate = 16000
    n = max(1, int(rate * duration))
    h = hval("sfx_" + name)
    base = 180 + h % 600
    kind = h % 4
    accent = name.split(".", 1)[-1]
    if accent.startswith("ui_"):
        base = 420 + h % 300
        kind = 0
    elif "error" in accent or "fail" in accent or "invalid" in accent:
        base = 170
        kind = 2
    elif "success" in accent or "ok" in accent or "complete" in accent or "level" in accent:
        base = 520
        kind = 3
    out = []
    phase = 0.0
    for i in range(n):
        t = i / rate
        env = min(1.0, i / (rate * 0.01 + 1e-9)) * max(0.0, 1.0 - i / n) ** 0.6
        if kind == 0:
            freq = base
            sample = math.sin(2 * math.pi * freq * t)
        elif kind == 1:
            freq = base * (1.0 + 0.4 * (1.0 - i / n))
            sample = math.sin(2 * math.pi * freq * t)
        elif kind == 2:
            freq = base * 0.75
            phase += freq / rate
            sample = 1.0 if (phase % 1.0) < 0.5 else -1.0
            sample *= 0.6
        else:
            step = i / n
            notes = [1.0, 1.25, 1.5, 2.0]
            freq = base * notes[min(3, int(step * 4))]
            sample = math.sin(2 * math.pi * freq * t)
        sample = sample * env * 0.5
        out.append(int(max(-1.0, min(1.0, sample)) * 28000))
    return out


def write_wav(path: Path, samples: list[int], rate: int = 16000) -> None:
    ensure_parent(path)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b"".join(struct.pack("<h", s) for s in samples))


def synth_music(asset_id: str) -> list[int]:
    rate = 16000
    duration = 3.2
    n = int(rate * duration)
    h = hval("music_" + asset_id)
    root = 110.0 * (2 ** ((h % 12) / 12.0))
    scale = [0, 3, 5, 7, 10, 12] if "hollow" in asset_id or "cinder" in asset_id else [0, 2, 4, 7, 9, 12]
    out = []
    bar = rate * 0.4
    for i in range(n):
        t = i / rate
        beat = int(i / bar) % len(scale)
        freq = root * (2 ** (scale[beat] / 12.0))
        pad = 0.35 * math.sin(2 * math.pi * root * 0.5 * t)
        lead = 0.25 * math.sin(2 * math.pi * freq * t) * (0.5 + 0.5 * math.sin(2 * math.pi * 1.25 * t))
        pulse = 0.18 * math.sin(2 * math.pi * freq * 2.0 * t) if (i % int(bar) < int(rate * 0.08)) else 0.0
        fade = min(1.0, i / (rate * 0.02)) * min(1.0, (n - i) / (rate * 0.02))
        sample = max(-1.0, min(1.0, (pad + lead + pulse) * 0.5 * fade))
        out.append(int(sample * 26000))
    return out


def synth_ambience(asset_id: str) -> list[int]:
    rate = 12000
    duration = 2.0
    n = int(rate * duration)
    h = hval("amb_" + asset_id)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / rate
        noise = math.sin(hval(f"{asset_id}_{i // 37}") % 2000 - 1000) * 0.5
        lp = lp * 0.9 + noise * 0.1
        tone = 0.12 * math.sin(2 * math.pi * (70 + h % 50) * t)
        fade = min(1.0, i / (rate * 0.1)) * min(1.0, (n - i) / (rate * 0.1))
        sample = max(-1.0, min(1.0, (lp + tone) * fade))
        out.append(int(sample * 18000))
    return out


# ------------------------------------------------------------ vfx/parallax/sprite

def draw_vfx_sheet(asset_id: str, shape: str, loop: bool) -> Image.Image:
    frame = 16
    frames = 4
    img = Image.new("RGBA", (frame * frames, frame), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    h = hval("vfx_" + asset_id)
    if "rain" in asset_id or "snow" in asset_id or "blizzard" in asset_id or "ashfall" in asset_id or "sandstorm" in asset_id:
        col = {
            "rain": PALETTE["water"], "snowfall": PALETTE["frost"], "blizzard": PALETTE["iron"],
            "ashfall": PALETTE["stone"], "sandstorm": PALETTE["sun"],
        }.get(asset_id.split(".")[-1], PALETTE["paper"])
        for f in range(frames):
            x0 = f * frame
            d.rectangle((x0, 0, x0 + frame - 1, frame - 1), outline=col)
            for k in range(5):
                x = (h + k * 3 + f * 2) % 14 + 1
                y = (h // 7 + k * 3 + f * 3) % 14 + 1
                if asset_id.endswith("rain") or asset_id.endswith("blizzard"):
                    d.line((x0 + x, y, x0 + x - 1, min(frame - 1, y + 3)), fill=col)
                elif asset_id.endswith("sandstorm"):
                    d.line((x0 + 2, y, x0 + 13, y), fill=col)
                else:
                    d.point((x0 + x, y), fill=col)
                    d.point((x0 + x + 1, y), fill=col)
    else:
        col = PALETTE["danger"] if "boss" in asset_id or "aurelith" in asset_id or "grovetusk" in asset_id or "cinder" in asset_id or "sirocco" in asset_id or "rime" in asset_id else PALETTE["sun"]
        if "enemy" in asset_id:
            col = PALETTE["arcane"]
        for f in range(frames):
            x0 = f * frame
            alpha = 180 + f * 18
            c = col[:3] + (min(255, alpha),)
            if shape == "circle":
                r = 3 + f * 1
                d.ellipse((x0 + 8 - r, 8 - r, x0 + 8 + r, 8 + r), outline=c, width=2)
            elif shape == "arc":
                d.arc((x0 + 2, 2, x0 + 14, 14), 200 + f * 15, 340 + f * 15, fill=c, width=2)
            else:
                d.line((x0 + 2, 13, x0 + 10 + f, 3), fill=c, width=2)
                d.line((x0 + 4, 14, x0 + 12 + f, 4), fill=c, width=1)
    return img


def draw_parallax(biome: str, surface_color: tuple[int, int, int, int]) -> Image.Image:
    w, h = 640, 360
    img = Image.new("RGBA", (w, h), (28, 34, 52, 255))
    d = ImageDraw.Draw(img)
    base = surface_color
    top = (28, 34, 52, 255)
    for y in range(h):
        t = y / (h - 1)
        col = tuple(int(top[i] * (1 - t) + base[i] * t) for i in range(3)) + (255,)
        d.line((0, y, w, y), fill=col)
    # far ridge
    for layer, (amp, base_y, shade) in enumerate(((70, 190, 0.55), (45, 240, 0.75), (25, 285, 0.95))):
        pts = [(0, h)]
        for x in range(0, w + 1, 8):
            hh = hval(f"{biome}_{layer}_{x // 8}") % amp
            pts.append((x, int(base_y - hh)))
        pts.append((w, h))
        col = tuple(int(c * shade) for c in base[:3]) + (255,)
        d.polygon(pts, fill=col)
    # a few original sky motes / ridges
    for k in range(18):
        x = hval(f"{biome}_star_x_{k}") % w
        y = hval(f"{biome}_star_y_{k}") % 150
        d.point((x, y), fill=(240, 226, 180, 255))
    return img


def draw_character_sheet(kind: str, name: str, size: tuple[int, int], anims: list[str], frames_per_anim: int = 4) -> Image.Image:
    fw, fh = size
    img = Image.new("RGBA", (fw * frames_per_anim, fh * len(anims)), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    h = hval(kind + "_" + name)
    body = PALETTE["skin"] if kind == "player" else tuple((80 + h % 150, 70 + (h // 7) % 150, 90 + (h // 13) % 140, 255))
    accent = tuple((120 + (h // 3) % 130, 100 + (h // 11) % 140, 60 + (h // 17) % 170, 255))
    ink = PALETTE["ink"]
    for ai, anim in enumerate(anims):
        for fi in range(frames_per_anim):
            ox = fi * fw
            oy = ai * fh
            bob = [0, -1, 0, 1][fi % 4] if anim in ("idle", "walk", "move", "social", "work", "talk") else 0
            cx = ox + fw // 2
            ground = oy + fh - 1
            # shadow
            d.ellipse((cx - fw // 4, ground - 2, cx + fw // 4, ground), fill=(0, 0, 0, 90))
            if anim == "death":
                d.rectangle((cx - fw // 3, ground - max(4, fh // 6), cx + fw // 3, ground), fill=body, outline=ink)
                continue
            # body
            bw = max(6, fw // 3)
            bh = max(8, int(fh * 0.55))
            by = ground - bh + bob
            d.rectangle((cx - bw // 2, by, cx + bw // 2, ground - 2 + bob), fill=body, outline=ink)
            d.rectangle((cx - bw // 2 + 1, by - max(4, fh // 5), cx + bw // 2 - 1, by - 1), fill=accent, outline=ink)
            # facing eye marker
            ex = cx + bw // 4
            ey = by - max(3, fh // 8)
            d.point((ex, ey), fill=PALETTE["ink"])
            if anim in ("attack", "telegraph"):
                d.line((cx + bw // 2, by + 2, cx + bw // 2 + fw // 4, by - fh // 5), fill=PALETTE["gold"], width=2)
            elif anim in ("jump", "fall"):
                d.line((cx - bw // 2, by + bh // 2, cx - bw // 2 - 2, by + bh // 2 + 2), fill=ink)
                d.line((cx + bw // 2, by + bh // 2, cx + bw // 2 + 2, by + bh // 2 + 2), fill=ink)
            elif anim in ("swim",):
                d.line((cx - bw // 2 - 2, ground - 3, cx + bw // 2 + 2, ground - 3), fill=PALETTE["water"], width=2)
            elif anim in ("walk", "run", "move", "social", "work"):
                step = 2 if fi % 2 == 0 else -2
                d.line((cx - 2, ground - 4, cx - 2 + step, ground - 1), fill=ink)
                d.line((cx + 2, ground - 4, cx + 2 - step, ground - 1), fill=ink)
    return img


# ------------------------------------------------------------------------ main

def main() -> None:
    assets: dict = {}

    # Fonts (third-party OFL; final assets, not placeholders).
    for asset_id, filename, family in (
        ("font.silkscreen", "Silkscreen-Regular.ttf", "Silkscreen"),
        ("font.sarabun", "Sarabun-Regular.ttf", "Sarabun"),
    ):
        save_manifest_entry(assets, asset_id, {
            "path": f"res://assets/fonts/{filename}",
            "category": "font",
            "status": "final",
            "license": "SIL OFL 1.1",
            "author": {"Silkscreen": "The Silkscreen Project Authors", "Sarabun": "The Sarabun Project Authors"}[family],
            "source_proof": f"https://github.com/google/fonts/tree/main/ofl/{family.lower()}; OFL text committed beside font",
            "family": family,
            "glyph_coverage": ["latin", "thai"] if family == "Sarabun" else ["latin"],
        })

    # Existing Phase 2 tile atlas placeholder (kept for legacy movement demo).
    save_manifest_entry(assets, "tileset.placeholder", {
        "path": "res://assets/tilesets/PLACEHOLDER_tileset.png",
        "category": "tileset",
        "status": "placeholder",
        "license": "MIT (original project work)",
        "author": "project",
        "source_proof": "Created for Phase 2 from flat colour values; original, not copied",
        "frame_size": [16, 16], "grid": [5, 1], "frames": 5,
    })

    # UI 9-slice/panels/widgets.
    ui_files = {
        "ui.panel": draw_panel(24, 24, (38, 44, 62, 245), (148, 160, 190, 255)),
        "ui.panel_contrast": draw_panel(24, 24, (8, 10, 16, 255), (255, 232, 110, 255)),
        "ui.button_normal": draw_panel(24, 16, (54, 64, 90, 255), (160, 172, 204, 255)),
        "ui.button_hover": draw_panel(24, 16, (74, 88, 124, 255), (232, 226, 204, 255)),
        "ui.button_pressed": draw_panel(24, 16, (42, 50, 72, 255), (230, 186, 74, 255)),
        "ui.button_disabled": draw_panel(24, 16, (46, 48, 56, 255), (96, 100, 112, 255)),
        "ui.button_focus": draw_panel(24, 16, (58, 70, 100, 255), (255, 214, 90, 255)),
        "ui.slot": draw_panel(18, 18, (30, 34, 48, 230), (110, 120, 146, 255), 2),
        "ui.slot_selected": draw_panel(18, 18, (48, 60, 88, 240), (230, 186, 74, 255), 2),
        "ui.touch_button": draw_panel(48, 48, (40, 48, 70, 190), (230, 226, 204, 200), 6),
        "ui.touch_stick_base": draw_panel(64, 64, (32, 38, 56, 150), (190, 198, 214, 180), 12),
        "ui.touch_stick_knob": draw_panel(32, 32, (92, 108, 144, 220), (232, 226, 204, 230), 8),
        "ui.bar_bg": draw_panel(24, 8, (20, 22, 30, 230), (70, 76, 92, 255), 1),
        "ui.bar_fill": draw_panel(24, 8, (214, 58, 66, 255), (255, 180, 180, 255), 1),
    }
    for asset_id, img in ui_files.items():
        rel = f"assets/ui/{asset_id.split('.', 1)[1]}.png"
        path = GAME / rel
        ensure_parent(path)
        img.save(path)
        save_manifest_entry(assets, asset_id, {
            "path": f"res://{rel}", "category": "ui_panel", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Generated deterministically by tools/generate_phase6_assets.py from original pixel shapes",
            "frame_size": list(img.size), "nine_slice": asset_id in ("ui.panel", "ui.panel_contrast", "ui.button_normal", "ui.button_hover", "ui.button_pressed", "ui.button_disabled", "ui.button_focus"),
        })

    # UI icons.
    for icon_name in sorted(set(UI_ICON_NAMES)):
        img = draw_ui_icon(icon_name)
        rel = f"assets/icons/ui/{icon_name}.png"
        path = GAME / rel
        ensure_parent(path)
        img.save(path)
        save_manifest_entry(assets, f"icon.ui.{icon_name}", {
            "path": f"res://{rel}", "category": "ui_icon", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Generated deterministically by tools/generate_phase6_assets.py; original pixel pictogram",
            "frame_size": [16, 16], "frames": 1,
        })

    # Item icons + icon_ref patch.
    for item_path in sorted((DATA / "items").glob("*.tres")):
        text = read_text(item_path)
        item_id = parse_ref(text, "id")
        if not item_id:
            continue
        category = parse_field(text, "category")
        rarity = parse_field(text, "rarity") or "common"
        suffix = item_id.split(".", 1)[1]
        img = draw_item_icon(item_id, category, rarity)
        rel = f"assets/icons/items/{suffix}.png"
        path = GAME / rel
        ensure_parent(path)
        img.save(path)
        asset_id = f"icon.item.{suffix}"
        save_manifest_entry(assets, asset_id, {
            "path": f"res://{rel}", "category": "item_icon", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Generated deterministically by tools/generate_phase6_assets.py; original pixel icon",
            "frame_size": [16, 16], "frames": 1, "item_id": item_id,
        })
        patch_resource_icon_ref(item_path, asset_id)

    # Status icons + icon_ref patch.
    for status_path in sorted((DATA / "statuses").glob("*.tres")):
        text = read_text(status_path)
        status_id = parse_ref(text, "id")
        if not status_id:
            continue
        suffix = status_id.split(".", 1)[1]
        tags = re.findall(r'"([^"]+)"', re.search(r'^tags\s*=.*$', text, re.M).group(0)) if re.search(r'^tags\s*=.*$', text, re.M) else []
        img = draw_status_icon(status_id, tags)
        rel = f"assets/icons/statuses/{suffix}.png"
        path = GAME / rel
        ensure_parent(path)
        img.save(path)
        asset_id = f"icon.status.{suffix}"
        save_manifest_entry(assets, asset_id, {
            "path": f"res://{rel}", "category": "status_icon", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Generated deterministically by tools/generate_phase6_assets.py; original pixel icon",
            "frame_size": [16, 16], "frames": 1, "status_id": status_id,
        })
        patch_resource_icon_ref(status_path, asset_id)

    # VFX sheets referenced by telegraph/weather data.
    vfx_specs: dict[str, tuple[str, bool]] = {}
    for t_path in sorted((DATA / "telegraphs").glob("*.tres")):
        text = read_text(t_path)
        vfx_id = parse_ref(text, "vfx_id")
        shape = parse_field(text, "shape") or "circle"
        if vfx_id:
            vfx_specs[vfx_id] = (shape, False)
    for w_path in sorted((DATA / "weather").glob("*.tres")):
        text = read_text(w_path)
        vfx_id = parse_ref(text, "vfx_id")
        if vfx_id and vfx_id not in vfx_specs:
            vfx_specs[vfx_id] = ("circle", True)
    for vfx_id, (shape, loop) in sorted(vfx_specs.items()):
        img = draw_vfx_sheet(vfx_id, shape, loop)
        suffix = vfx_id.split(".", 1)[1]
        rel = f"assets/vfx/{suffix}.png"
        path = GAME / rel
        ensure_parent(path)
        img.save(path)
        save_manifest_entry(assets, vfx_id, {
            "path": f"res://{rel}", "category": "vfx", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Generated deterministically by tools/generate_phase6_assets.py; original VFX frames",
            "frame_size": [16, 16], "grid": [4, 1], "frames": 4, "fps": 12, "loop": loop, "blend": "mix",
        })

    # Parallax backgrounds from biome refs.
    for b_path in sorted((DATA / "biomes").glob("*.tres")):
        text = read_text(b_path)
        ref = parse_ref(text, "parallax_ref")
        if not ref:
            continue
        m = re.search(r'^surface_color\s*=\s*Color\(([^)]+)\)', text, re.M)
        vals = [float(x) for x in m.group(1).split(",")] if m else [0.4, 0.4, 0.5]
        color = (int(vals[0] * 255) % 256, int(vals[1] * 255) % 256, int(vals[2] * 255) % 256, 255)
        img = draw_parallax(ref, color)
        suffix = ref.split(".", 1)[1]
        rel = f"assets/backgrounds/{suffix}.png"
        path = GAME / rel
        ensure_parent(path)
        img.save(path)
        save_manifest_entry(assets, ref, {
            "path": f"res://{rel}", "category": "parallax", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Generated deterministically by tools/generate_phase6_assets.py from original ridge/mote shapes",
            "frame_size": [640, 360], "layers": 3, "loop": True,
        })

    # SFX ids from data plus UI/gameplay cue set.
    sfx_ids = set()
    for p in list((DATA / "telegraphs").glob("*.tres")) + list((DATA / "weather").glob("*.tres")):
        ref = parse_ref(read_text(p), "sfx_id")
        if ref:
            sfx_ids.add(ref)
    extra_sfx = [
        "sfx.ui_focus", "sfx.ui_accept", "sfx.ui_cancel", "sfx.ui_tab", "sfx.ui_slider",
        "sfx.ui_save_ok", "sfx.ui_save_error", "sfx.ui_delete_confirm", "sfx.jump", "sfx.land_light",
        "sfx.land_heavy", "sfx.footstep_grass", "sfx.footstep_sand", "sfx.footstep_snow", "sfx.footstep_stone",
        "sfx.footstep_wood", "sfx.swim", "sfx.hurt", "sfx.death", "sfx.dash", "sfx.splash", "sfx.respawn",
        "sfx.tool_hit", "sfx.block_break_stone", "sfx.block_break_wood", "sfx.block_break_soft", "sfx.block_place",
        "sfx.wall_place", "sfx.till", "sfx.harvest", "sfx.seed_plant", "sfx.swing_light", "sfx.swing_heavy",
        "sfx.bow_shot", "sfx.magic_cast", "sfx.projectile_hit", "sfx.melee_hit", "sfx.enemy_hurt",
        "sfx.enemy_death", "sfx.boss_hurt", "sfx.boss_death", "sfx.status_tick", "sfx.pickup", "sfx.craft_ok",
        "sfx.craft_fail", "sfx.equip", "sfx.consume_potion", "sfx.consume_meal", "sfx.transfer", "sfx.invalid",
        "sfx.day_night", "sfx.chest_open", "sfx.chest_close", "sfx.door_open", "sfx.door_close", "sfx.station_use",
        "sfx.shrine_discover", "sfx.quest_accept", "sfx.quest_complete", "sfx.level_up", "sfx.skill_learn",
        "sfx.respec", "sfx.talk", "sfx.trade_buy", "sfx.trade_sell", "sfx.housing_ok", "sfx.housing_fail",
        "sfx.notice_refresh", "sfx.boss_phase", "sfx.arena_gate_open", "sfx.arena_gate_close", "sfx.drown",
        "sfx.lava_sizzle", "sfx.low_health", "sfx.save_ok", "sfx.save_error", "sfx.pickup_blocked",
        "sfx.weather_warning", "sfx.shrine_activate",
    ]
    sfx_ids.update(extra_sfx)
    for sfx_id in sorted(sfx_ids):
        suffix = sfx_id.split(".", 1)[1]
        is_ui = suffix.startswith("ui_")
        duration = 0.09 if is_ui else 0.18
        samples = synth_sfx(sfx_id, duration, "UI" if is_ui else "SFX")
        rel = f"assets/audio/sfx/{suffix}.wav"
        path = GAME / rel
        write_wav(path, samples)
        save_manifest_entry(assets, sfx_id, {
            "path": f"res://{rel}", "category": "sfx", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Synthesized deterministically by tools/generate_phase6_assets.py; original waveform",
            "duration_sec": duration, "bus": "UI" if is_ui else "SFX", "loop": False,
        })

    # Music ids from data + menu.
    music_ids = {"music.menu"}
    for folder in ("biomes", "bosses"):
        for p in sorted((DATA / folder).glob("*.tres")):
            ref = parse_ref(read_text(p), "music_id")
            if ref:
                music_ids.add(ref)
    for music_id in sorted(music_ids):
        suffix = music_id.split(".", 1)[1]
        samples = synth_music(music_id)
        rel = f"assets/audio/music/{suffix}.wav"
        path = GAME / rel
        write_wav(path, samples)
        save_manifest_entry(assets, music_id, {
            "path": f"res://{rel}", "category": "music", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Synthesized deterministically by tools/generate_phase6_assets.py; original loop",
            "duration_sec": 3.2, "bus": "Music", "loop": True,
        })

    # Ambience ids from data + weather/cave/sky extras.
    ambience_ids = set()
    for p in sorted((DATA / "biomes").glob("*.tres")):
        ref = parse_ref(read_text(p), "ambience_id")
        if ref:
            ambience_ids.add(ref)
    ambience_ids.update([
        "ambience.weather.rain", "ambience.weather.sandstorm", "ambience.weather.snowfall",
        "ambience.weather.blizzard", "ambience.weather.ashfall", "ambience.cave.drip", "ambience.sky",
    ])
    for amb_id in sorted(ambience_ids):
        suffix = amb_id.split(".", 1)[1]
        samples = synth_ambience(amb_id)
        rel = f"assets/audio/ambience/{suffix.replace('.', '_')}.wav"
        path = GAME / rel
        write_wav(path, samples)
        save_manifest_entry(assets, amb_id, {
            "path": f"res://{rel}", "category": "ambience", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Synthesized deterministically by tools/generate_phase6_assets.py; original loop",
            "duration_sec": 2.0, "bus": "Ambience", "loop": True,
        })

    # Character sprite sheets (original placeholders, 4 frames per animation).
    player_anims = ["idle", "walk", "run", "jump", "fall", "land", "attack", "use", "hurt", "death", "swim"]
    def write_sprite(asset_id: str, rel: str, size: tuple[int, int], anims: list[str], owner_id: str) -> None:
        img = draw_character_sheet(asset_id, asset_id, size, anims)
        path = GAME / rel
        ensure_parent(path)
        img.save(path)
        fps_map = {"idle": 8, "walk": 8, "run": 12, "jump": 12, "fall": 12, "land": 12, "attack": 12,
                   "use": 10, "hurt": 12, "death": 8, "swim": 8, "move": 8, "telegraph": 12, "phase": 10,
                   "work": 8, "talk": 8, "sleep": 6, "social": 8}
        loop_map = {"idle", "walk", "run", "swim", "move", "work", "talk", "sleep", "social", "telegraph"}
        animations = {a: {"row": i, "frames": 4, "fps": fps_map.get(a, 8), "loop": a in loop_map} for i, a in enumerate(anims)}
        save_manifest_entry(assets, asset_id, {
            "path": f"res://{rel}", "category": "sprite", "status": "placeholder",
            "license": "MIT (original project work)", "author": "project",
            "source_proof": "Generated deterministically by tools/generate_phase6_assets.py; original pixel silhouette sheet",
            "frame_size": list(size), "grid": [4, len(anims)], "frames": 4 * len(anims),
            "pivot": [size[0] // 2, size[1]], "facing": "right", "animations": animations, "owner_id": owner_id,
        })
    write_sprite("sprite.player", "assets/sprites/player.png", (32, 48), player_anims, "player")
    npc_anims = ["idle", "walk", "work", "talk", "sleep"]
    for p in sorted((DATA / "npcs").glob("*.tres")):
        npc_id = parse_ref(read_text(p), "id")
        nm = npc_id.split(".", 1)[1]
        write_sprite(f"sprite.npc.{nm}", f"assets/sprites/npc_{nm}.png", (32, 48), npc_anims, npc_id)
    enemy_anims = ["idle", "move", "attack", "telegraph", "hurt", "death"]
    for p in sorted((DATA / "enemies").glob("*.tres")):
        enemy_id = parse_ref(read_text(p), "id")
        nm = enemy_id.split(".", 1)[1]
        write_sprite(f"sprite.enemy.{nm}", f"assets/sprites/enemy_{nm}.png", (32, 32), enemy_anims, enemy_id)
    boss_anims = ["idle", "move", "telegraph", "attack", "hurt", "phase", "death"]
    for p in sorted((DATA / "bosses").glob("*.tres")):
        boss_id = parse_ref(read_text(p), "id")
        nm = boss_id.split(".", 1)[1]
        write_sprite(f"sprite.boss.{nm}", f"assets/sprites/boss_{nm}.png", (64, 64), boss_anims, boss_id)

    manifest = {
        "manifest_version": 1,
        "generator": "tools/generate_phase6_assets.py",
        "note": "All status=placeholder assets are original development art/audio generated deterministically for this project; replace with final polish before release (Phase 7/9).",
        "assets": {k: assets[k] for k in sorted(assets)},
    }
    manifest_path = ASSETS / "art_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Generated {len(assets)} manifest asset entries -> {manifest_path}")
    cats: dict[str, int] = {}
    for e in assets.values():
        cats[e["category"]] = cats.get(e["category"], 0) + 1
    print("Categories:", ", ".join(f"{k}={v}" for k, v in sorted(cats.items())))


if __name__ == "__main__":
    main()

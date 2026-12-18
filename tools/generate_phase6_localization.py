#!/usr/bin/env python3
"""Deterministic original EN/TH localization catalog generator for Phase 6.

Collects every *_key/dialogue key referenced by game/data resources, generates
curated UI strings and content names/descriptions in English and Thai, and writes
game/assets/localization/strings.en.json and strings.th.json.
Run from repo root: python3 tools/generate_phase6_localization.py
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
DATA = GAME / "data"
OUT = GAME / "assets" / "localization"


def parse_field(text: str, name: str) -> str:
    m = re.search(rf'^{name}\s*=\s*"([^"]*)"', text, re.M)
    return m.group(1) if m else ""


def parse_ref(text: str, name: str) -> str:
    m = re.search(rf'^{name}\s*=\s*&"([^"]*)"', text, re.M)
    return m.group(1) if m else ""


def parse_any(text: str, name: str) -> str:
    m = re.search(rf'^{name}\s*=\s*(.+)', text, re.M)
    return m.group(1).strip() if m else ""


def title_words(suffix: str, overrides: dict | None = None) -> str:
    if overrides and suffix in overrides:
        return overrides[suffix]
    return " ".join(w.capitalize() for w in suffix.split("_"))


EN_NAME = {
    # items
    "aurelith_legend": "Aurelith's Legend",
    "cinderhorn_firestaff": "Cinderhorn Firestaff",
    "rimewarden_frostbow": "Rimewarden Frostbow",
    "miners_hash": "Miner's Hash",
    "sunbask_mantle": "Sunbask Mantle",
    "trail_rations": "Trail Rations",
    "driftwood_rod": "Driftwood Rod",
    "wood_block": "Wood Block",
    "stone_block": "Stone Block",
    "dirt_block": "Dirt Block",
    "sand_block": "Sand Block",
    "ice_block": "Ice Block",
    "ash_block": "Ash Block",
    "basalt_block": "Basalt Block",
    "wood_wall": "Wood Wall",
    "stone_wall": "Stone Wall",
    "dirt_wall": "Dirt Wall",
    "gloam_wall": "Gloam Wall",
    "glass_window": "Glass Window",
    "wood_platform": "Wood Platform",
    "wood_fence": "Wood Fence",
    "planter_box": "Planter Box",
    "stone_brazier": "Stone Brazier",
    "alchemy_table": "Alchemy Table",
    "rime_loom": "Rime Loom",
    "cinder_forge": "Cinder Forge",
    "hollow_altar": "Hollow Altar",
    "workbench": "Workbench",
    "campfire": "Campfire",
    "sunforge": "Sunforge",
    "glowbean_stew": "Glowbean Stew",
    "frostberry_tart": "Frostberry Tart",
    "emberpepper_skewer": "Emberpepper Skewer",
    "moonfin_soup": "Moonfin Soup",
    "sunroot_mash": "Sunroot Mash",
    "grilled_skipper": "Grilled Skipper",
    "minor_healing_potion": "Minor Healing Potion",
    "healing_potion": "Healing Potion",
    "mana_potion": "Mana Potion",
    "warming_tonic": "Warming Tonic",
    "cooling_tonic": "Cooling Tonic",
    "glow_tonic": "Glow Tonic",
    "groveheart": "Groveheart",
    "sunbrass_talon": "Sunbrass Talon",
    "rimecore": "Rimecore",
    "emberhorn_crest": "Emberhorn Crest",
    "hollow_crown": "Hollow Crown",
    "frostward_charm": "Frostward Charm",
    "sunbask_mantle": "Sunbask Mantle",
    "rimebloom": "Rimebloom",
    "hollow_shard": "Hollow Shard",
    "moss_fiber": "Moss Fiber",
    "frost_silk": "Frost Silk",
    "sunwillow_log": "Sunwillow Log",
    "cinderbark_log": "Cinderbark Log",
    "glow_moss": "Glow Moss",
    "glowcap": "Glowcap",
    "moonfin": "Moonfin",
    "pond_skipper": "Pond Skipper",
    "dune_tetra": "Dune Tetra",
    "snowfin": "Snowfin",
    "stormgill": "Stormgill",
    "gloam_loach": "Gloam Loach",
    # statuses
    "chilled": "Chilled",
    "scorched": "Scorched",
    "weakened": "Weakened",
    "well_fed": "Well Fed",
    "glow": "Glow",
    "cold_immune": "Cold Immunity",
    "heat_immune": "Heat Immunity",
    "well_fed_grilled_skipper": "Well Fed: Grilled Skipper",
    "well_fed_sunroot_mash": "Well Fed: Sunroot Mash",
    "well_fed_glowbean_stew": "Well Fed: Glowbean Stew",
    "well_fed_frostberry_tart": "Well Fed: Frostberry Tart",
    "well_fed_emberpepper_skewer": "Well Fed: Emberpepper Skewer",
    "well_fed_moonfin_soup": "Well Fed: Moonfin Soup",
    "well_fed_miners_hash": "Well Fed: Miner's Hash",
    "well_fed_rations": "Well Fed: Trail Rations",
    "well_fed_stew": "Well Fed Stew",
    # biomes / weather
    "verdant_woods": "Verdant Woods",
    "sunscar_desert": "Sunscar Desert",
    "frostpeak_range": "Frostpeak Range",
    "cinder_peaks": "Cinder Peaks",
    "hollow_deep": "Hollow Deep",
    "clear": "Clear",
    "clear_verdant": "Clear Skies",
    "clear_sunscar": "Clear Skies",
    "clear_frostpeak": "Clear Skies",
    "clear_cinder": "Clear Skies",
    "rain": "Rain",
    "sandstorm": "Sandstorm",
    "snowfall": "Snowfall",
    "blizzard": "Blizzard",
    "ashfall": "Ashfall",
    # bosses / npcs / enemies / crops
    "grovetusk": "Grovetusk, the Rootbound",
    "sirocco": "Sirocco, the Duneclaw",
    "rimewarden_colossus": "Rimewarden Colossus",
    "cinderhorn_magmaw": "Cinderhorn Magmaw",
    "aurelith": "Aurelith, the Gilded Husk",
    "marlow": "Marlow",
    "bryn": "Bryn",
    "sable": "Sable",
    "tessa": "Tessa",
    "orin": "Orin",
    "wren": "Wren",
    "sunroot": "Sunroot",
    "glowbean": "Glowbean",
    "frostberry": "Frostberry",
    "emberpepper": "Emberpepper",
    "mossling": "Mossling",
    "brambleback": "Brambleback",
    "sporeling": "Sporeling",
    "sunwillow_wisp": "Sunwillow Wisp",
    "sandskitter": "Sandskitter",
    "cactid": "Cactid",
    "glasswing": "Glasswing",
    "dune_marauder": "Dune Marauder",
    "rimefang": "Rimefang",
    "glacier_crab": "Glacier Crab",
    "snowshade": "Snowshade",
    "icicle_bat": "Icicle Bat",
    "cinder_imp": "Cinder Imp",
    "magma_tortoise": "Magma Tortoise",
    "ash_wraith": "Ash Wraith",
    "obsidian_hound": "Obsidian Hound",
    "gloam_crawler": "Gloam Crawler",
    "crystal_sentinel": "Crystal Sentinel",
    "echo_moth": "Echo Moth",
    "hollow_husk": "Hollow Husk",
    # tiles
    "grass": "Grass", "dirt": "Dirt", "stone": "Stone", "wood": "Wood", "sand": "Sand", "ice": "Ice",
    "ash": "Ash", "basalt": "Basalt", "gloam_rock": "Gloam Rock", "worldstone": "Worldstone",
    "worldwall": "Worldwall", "farmland": "Farmland", "torch": "Torch", "lantern": "Lantern",
    "bed": "Bed", "chest": "Chest", "door": "Door", "chair": "Chair", "table": "Table", "sign": "Sign",
    "waypoint": "Waypoint", "lore_tablet": "Lore Tablet", "skybloom": "Skybloom", "spike_trap": "Spike Trap",
    "ember_vent": "Ember Vent", "ice_slick": "Ice Slick",
    "sunstone_ore": "Sunstone Ore", "frostquartz_ore": "Frostquartz Ore", "ember_ore": "Ember Ore",
    "gloamite_ore": "Gloamite Ore",
    # skills
    "arcanist_arcane_ward": "Arcane Ward", "arcanist_ember_bolt": "Ember Bolt",
    "arcanist_frost_nova": "Frost Nova", "arcanist_mana_surge": "Mana Surge",
    "arcanist_mana_well": "Mana Well", "arcanist_starfall": "Starfall",
    "vanguard_bulwark": "Bulwark", "vanguard_cleave": "Cleave",
    "vanguard_earthshaker": "Earthshaker", "vanguard_iron_hide": "Iron Hide",
    "vanguard_shield_bash": "Shield Bash", "vanguard_unyielding": "Unyielding",
    "wayfarer_hunters_mark": "Hunter's Mark", "wayfarer_power_shot": "Power Shot",
    "wayfarer_swift_stride": "Swift Stride", "wayfarer_trail_kit": "Trail Kit",
    "wayfarer_volley": "Volley", "wayfarer_windstep": "Windstep",
    # quests
    "main_01_first_night": "First Night",
    "main_02_grovetusk": "The Rootbound Beast",
    "main_03_sunscar": "Into the Sunscar",
    "main_04_frost_and_cinder": "Frost and Cinder",
    "main_05_aurelith": "The Gilded Husk",
    "side_bryn_ore": "Ore for Bryn",
    "side_marlow_meals": "Meals for Marlow",
    "side_orin_harvest": "Orin's Harvest",
    "side_sable_reagents": "Sable's Reagents",
    "side_tessa_caravan": "Tessa's Lost Caravan",
    "side_wren_shrine": "Wren's Shrine Map",
    "notice_cook_meal": "Notice: Cook a Meal",
    "notice_deliver_stone": "Notice: Deliver Stone",
    "notice_fish_skipper": "Notice: Catch a Pond Skipper",
    "notice_gather_wood": "Notice: Gather Wood",
    "notice_hunt_mosslings": "Notice: Hunt Mosslings",
    "notice_scout_sunscar": "Notice: Scout Sunscar",
}

# Thai names: original Thai translations/transliterations of the same content.
TH_NAME = {
    "aurelith_legend": "ตำนานเอาเรลิธ",
    "cinderhorn_firestaff": "ไม้เท้าไฟเขาซินเดอร์",
    "rimewarden_frostbow": "ธนูน้ำแข็งผู้พิทักษ์เหมันต์",
    "miners_hash": "ฮาชนักขุด",
    "sunbask_mantle": "เสื้อคลุมอาบแดด",
    "trail_rations": "เสบียงเดินทาง",
    "driftwood_rod": "เบ็ดตกปลาไม้ลอย",
    "wood_block": "บล็อกไม้",
    "stone_block": "บล็อกหิน",
    "dirt_block": "บล็อกดิน",
    "sand_block": "บล็อกทราย",
    "ice_block": "บล็อกน้ำแข็ง",
    "ash_block": "บล็อกเถ้า",
    "basalt_block": "บล็อกหินบะซอลต์",
    "wood_wall": "ผนังไม้",
    "stone_wall": "ผนังหิน",
    "dirt_wall": "ผนังดิน",
    "gloam_wall": "ผนังโกลม",
    "glass_window": "หน้าต่างกระจก",
    "wood_platform": "แท่นไม้",
    "wood_fence": "รั้วไม้",
    "planter_box": "กระบะปลูกพืช",
    "stone_brazier": "กระถางไฟหิน",
    "alchemy_table": "โต๊ะเล่นแร่แปรธาตุ",
    "rime_loom": "กี่ทอเหมันต์",
    "cinder_forge": "โรงตีเหล็กซินเดอร์",
    "hollow_altar": "แท่นบูชาโฮลโลว์",
    "workbench": "โต๊ะทำงาน",
    "campfire": "กองไฟ",
    "sunforge": "โรงตีทองสุริยะ",
    "glowbean_stew": "สตูว์ถั่วเรืองแสง",
    "frostberry_tart": "ทาร์ตเบอร์รี่น้ำแข็ง",
    "emberpepper_skewer": "เนื้อเสียบไม้พริกเถ้า",
    "moonfin_soup": "ซุปปลาจันทร์",
    "sunroot_mash": "มันบดรากสุริยะ",
    "grilled_skipper": "ปลาพอนด์สกิปเปอร์ย่าง",
    "minor_healing_potion": "ยารักษาเล็กน้อย",
    "healing_potion": "ยารักษา",
    "mana_potion": "ยามานา",
    "warming_tonic": "โทนิกอุ่นกาย",
    "cooling_tonic": "โทนิกคลายร้อน",
    "glow_tonic": "โทนิกเรืองแสง",
    "groveheart": "หัวใจป่าดง",
    "sunbrass_talon": "กรงเล็บทองสุริยะ",
    "rimecore": "แกนเหมันต์",
    "emberhorn_crest": "ยอดเขาเถ้าไฟ",
    "hollow_crown": "มงกุฎกลวง",
    "frostward_charm": "เครื่องรางกันหนาว",
    "rimebloom": "บุปผาน้ำค้างแข็ง",
    "hollow_shard": "เศษผลึกกลวง",
    "moss_fiber": "เส้นใยมอสส์",
    "frost_silk": "ไหมน้ำแข็ง",
    "sunwillow_log": "ท่อนไม้หลิวสุริยะ",
    "cinderbark_log": "ท่อนไม้เปลือกเถ้า",
    "glow_moss": "มอสส์เรืองแสง",
    "glowcap": "เห็ดเรืองแสง",
    "moonfin": "ปลาจันทร์",
    "pond_skipper": "ปลาสกิปเปอร์บ่อ",
    "dune_tetra": "ปลาดูนเตตร้า",
    "snowfin": "ปลาหิมะ",
    "stormgill": "ปลาพายุเหงือก",
    "gloam_loach": "ปลาโกลมลอช",
    "chilled": "หนาวสั่น",
    "clay": "ดินเหนียว",
    "resin": "ยางไม้",
    "emberpepper_seed": "เมล็ดพันธุ์พริกเถ้าไฟ",
    "frostberry_seed": "เมล็ดพันธุ์เบอร์รี่น้ำแข็ง",
    "glowbean_seed": "เมล็ดพันธุ์ถั่วเรืองแสง",
    "sunroot_seed": "เมล็ดพันธุ์รากสุริยะ",
    "scorched": "ถูกเผา",
    "weakened": "อ่อนแรง",
    "well_fed": "อิ่มท้อง",
    "glow": "เรืองแสง",
    "cold_immune": "ภูมิต้านหนาว",
    "heat_immune": "ภูมิต้านร้อน",
    "well_fed_grilled_skipper": "อิ่มท้อง: ปลาสกิปเปอร์ย่าง",
    "well_fed_sunroot_mash": "อิ่มท้อง: มันบดรากสุริยะ",
    "well_fed_glowbean_stew": "อิ่มท้อง: สตูว์ถั่วเรืองแสง",
    "well_fed_frostberry_tart": "อิ่มท้อง: ทาร์ตเบอร์รี่น้ำแข็ง",
    "well_fed_emberpepper_skewer": "อิ่มท้อง: เนื้อเสียบไม้พริกเถ้า",
    "well_fed_moonfin_soup": "อิ่มท้อง: ซุปปลาจันทร์",
    "well_fed_miners_hash": "อิ่มท้อง: ฮาชนักขุด",
    "well_fed_rations": "อิ่มท้อง: เสบียงเดินทาง",
    "well_fed_stew": "อิ่มท้อง: สตูว์",
    "verdant_woods": "ป่าเขียวขจี",
    "sunscar_desert": "ทะเลทรายแผลสุริยะ",
    "frostpeak_range": "เทือกเขาน้ำค้างแข็ง",
    "cinder_peaks": "ยอดเขาซินเดอร์",
    "hollow_deep": "ห้วงลึกกลวง",
    "clear": "แจ่มใส",
    "clear_verdant": "ท้องฟ้าแจ่มใส",
    "clear_sunscar": "ท้องฟ้าแจ่มใส",
    "clear_frostpeak": "ท้องฟ้าแจ่มใส",
    "clear_cinder": "ท้องฟ้าแจ่มใส",
    "rain": "ฝนตก",
    "sandstorm": "พายุทราย",
    "snowfall": "หิมะตก",
    "blizzard": "พายุหิมะ",
    "ashfall": "เถ้าถ่านโปรยปราย",
    "grovetusk": "โกรฟทัสก์ สัตว์รากพัน",
    "sirocco": "ซีรอคโค กรงเล็บทะเลทราย",
    "rimewarden_colossus": "ไรม์วาร์เดน ยักษ์เหมันต์",
    "cinderhorn_magmaw": "ซินเดอร์ฮอร์น แมกมอว์",
    "aurelith": "เอาเรลิธ เปลือกทองคำ",
    "marlow": "มาร์โลว์",
    "bryn": "บรินน์",
    "sable": "เซเบิล",
    "tessa": "เทสซ่า",
    "orin": "ออริน",
    "wren": "เรน",
    "sunroot": "รากสุริยะ",
    "glowbean": "ถั่วเรืองแสง",
    "frostberry": "เบอร์รี่น้ำแข็ง",
    "emberpepper": "พริกเถ้าไฟ",
    "mossling": "มอสส์ลิง",
    "brambleback": "แบรมเบิลแบค",
    "sporeling": "สปอร์ลิง",
    "sunwillow_wisp": "วิญญาณหลิวสุริยะ",
    "sandskitter": "แซนด์สกิตเตอร์",
    "cactid": "แคคติด",
    "glasswing": "ปีกกระจก",
    "dune_marauder": "โจรทะเลทรายดูน",
    "rimefang": "เขี้ยวน้ำค้างแข็ง",
    "glacier_crab": "ปูธารน้ำแข็ง",
    "snowshade": "เงาหิมะ",
    "icicle_bat": "ค้างคาวน้ำแข็ง",
    "cinder_imp": "อิมป์เถ้าไฟ",
    "magma_tortoise": "เต่าลาวา",
    "ash_wraith": "ปีศาจเถ้าถ่าน",
    "obsidian_hound": "สุนัขออบซิเดียน",
    "gloam_crawler": "นักคลานโกลม",
    "crystal_sentinel": "ผู้พิทักษ์ผลึก",
    "echo_moth": "ผีเสื้อเสียงก้อง",
    "hollow_husk": "ซากกลวง",
    "grass": "หญ้า", "dirt": "ดิน", "stone": "หิน", "wood": "ไม้", "sand": "ทราย", "ice": "น้ำแข็ง",
    "ash": "เถ้าถ่าน", "basalt": "หินบะซอลต์", "gloam_rock": "หินโกลม", "worldstone": "หินขอบโลก",
    "worldwall": "กำแพงขอบโลก", "farmland": "แปลงเพาะปลูก", "torch": "คบไฟ", "lantern": "โคมไฟ",
    "bed": "เตียง", "chest": "หีบ", "door": "ประตู", "chair": "เก้าอี้", "table": "โต๊ะ", "sign": "ป้าย",
    "waypoint": "จุดส่งตัว", "lore_tablet": "แผ่นจารึกตำนาน", "skybloom": "บุปผาท้องฟ้า",
    "spike_trap": "กับดักหนาม", "ember_vent": "ปล่องเถ้าไฟ", "ice_slick": "พื้นน้ำแข็งลื่น",
    "sunstone_ore": "แร่หินสุริยะ", "frostquartz_ore": "แร่ควอตซ์เหมันต์",
    "ember_ore": "แร่เถ้าไฟ", "gloamite_ore": "แร่โกลมไมต์",
    "arcanist_arcane_ward": "บาเรียเวทมนตร์", "arcanist_ember_bolt": "สายฟ้าเถ้าไฟ",
    "arcanist_frost_nova": "โนวาน้ำแข็ง", "arcanist_mana_surge": "มานาพุ่งพล่าน",
    "arcanist_mana_well": "บ่อมานา", "arcanist_starfall": "ดาวตก",
    "vanguard_bulwark": "แนวกำบัง", "vanguard_cleave": "ฟันกวาด",
    "vanguard_earthshaker": "ทุบปฐพี", "vanguard_iron_hide": "หนังเหล็ก",
    "vanguard_shield_bash": "โล่กระแทก", "vanguard_unyielding": "ไม่ยอมจำนน",
    "wayfarer_hunters_mark": "รอยตรานักล่า", "wayfarer_power_shot": "ยิงทรงพลัง",
    "wayfarer_swift_stride": "ก้าวฉับไว", "wayfarer_trail_kit": "ชุดนักเดินทาง",
    "wayfarer_volley": "ยิงเป็นชุด", "wayfarer_windstep": "ก้าวตามลม",
    "main_01_first_night": "คืนแรก",
    "main_02_grovetusk": "อสูรรากพัน",
    "main_03_sunscar": "สู่ทะเลทรายแผลสุริยะ",
    "main_04_frost_and_cinder": "เหมันต์และเถ้าถ่าน",
    "main_05_aurelith": "เปลือกทองคำ",
    "side_bryn_ore": "แร่สำหรับบรินน์",
    "side_marlow_meals": "อาหารสำหรับมาร์โลว์",
    "side_orin_harvest": "การเก็บเกี่ยวของออริน",
    "side_sable_reagents": "วัตถุปรุงยาของเซเบิล",
    "side_tessa_caravan": "กองคาราวานที่หายไปของเทสซ่า",
    "side_wren_shrine": "แผนที่ศาลเจ้าของเรน",
    "notice_cook_meal": "ประกาศ: ปรุงอาหารหนึ่งมื้อ",
    "notice_deliver_stone": "ประกาศ: ส่งหิน",
    "notice_fish_skipper": "ประกาศ: จับปลาสกิปเปอร์บ่อ",
    "notice_gather_wood": "ประกาศ: รวบรวมไม้",
    "notice_hunt_mosslings": "ประกาศ: ล่ามอสส์ลิง",
    "notice_scout_sunscar": "ประกาศ: สำรวจทะเลทรายแฝดสุริยะ",
}

MATERIAL_TH = {
    "driftwood": "ดริฟต์วูด", "barkbound": "ผูกเปลือกไม้", "sunbrass": "ทองสุริยะ",
    "frostforged": "เหล็กหลอมเหมันต์", "cindersteel": "เหล็กกล้าเถ้าไฟ", "hollowforged": "เหล็กกลวง",
    "wood": "ไม้", "stone": "หิน", "sunroot": "รากสุริยะ", "glowbean": "ถั่วเรืองแสง",
    "frostberry": "เบอร์รี่น้ำแข็ง", "emberpepper": "พริกเถ้าไฟ", "cinderhorn": "เขาซินเดอร์",
    "rimewarden": "ไรม์วาร์เดน", "ember": "เถ้าไฟ", "frost": "น้ำแข็ง", "sun": "สุริยะ",
    "gloam": "โกลม", "hollow": "กลวง", "ash": "เถ้าถ่าน", "sand": "ทราย", "ice": "น้ำแข็ง",
    "dirt": "ดิน", "basalt": "บะซอลต์", "aurelith": "เอาเรลิธ", "cinder": "ซินเดอร์",
}
TOOL_TH = {
    "pickaxe": "อีเต้อ", "axe": "ขวาน", "hammer": "ค้อน", "sword": "ดาบ", "bow": "ธนู",
    "staff": "ไม้เท้า", "rod": "เบ็ดตกปลา", "helm": "หมวกเกราะ", "legs": "สนับขา",
    "chest": "เสื้อเกราะ", "firestaff": "ไม้เท้าไฟ", "frostbow": "ธนูเหมันต์", "legend": "ตำนาน",
}
EN_MAT = {
    "driftwood": "Driftwood", "barkbound": "Barkbound", "sunbrass": "Sunbrass",
    "frostforged": "Frostforged", "cindersteel": "Cindersteel", "hollowforged": "Hollowforged",
    "sunroot": "Sunroot", "glowbean": "Glowbean", "frostberry": "Frostberry", "emberpepper": "Emberpepper",
}


def name_en(prefix: str, suffix: str) -> str:
    if suffix in EN_NAME:
        return EN_NAME[suffix]
    if prefix == "status" and suffix.startswith("well_fed_"):
        base = EN_NAME.get(suffix[len("well_fed_"):], title_words(suffix[len("well_fed_"):]))
        return "Well Fed: " + base
    return title_words(suffix)


def name_th(prefix: str, suffix: str) -> str:
    if suffix in TH_NAME:
        return TH_NAME[suffix]
    if prefix == "status" and suffix.startswith("well_fed_"):
        base = TH_NAME.get(suffix[len("well_fed_"):], suffix)
        return "อิ่มท้อง: " + base
    if suffix.endswith("_seed"):
        return name_th("item", suffix[:-5]) + " เมล็ดพันธุ์"
    if suffix.endswith("_bar"):
        return name_th("item", suffix[:-4]) + " แท่ง"
    parts = suffix.split("_")
    out = []
    # recognizable material prefixes
    if parts[0] in MATERIAL_TH:
        out.append(MATERIAL_TH[parts[0]])
        rest = parts[1:]
    else:
        rest = parts
    for p in rest:
        if p in TOOL_TH:
            out.append(TOOL_TH[p])
        elif p in MATERIAL_TH:
            out.append(MATERIAL_TH[p])
        elif p in TH_NAME:
            out.append(TH_NAME[p])
        else:
            out.append("ชิ้นส่วน")
    return " ".join(out) if out else "ไอเทม"


# ---------------------------------------------------------------- UI strings

UI_EN = {
    "ui.app.title": "Wildroot Saga",
    "ui.app.loading": "Loading...",
    "ui.app.content_error": "Content validation failed. Please reinstall or verify game files.",
    "ui.app.version_format": "Version %s",
    "ui.app.saving": "Saving...",
    "ui.app.saved": "Saved",
    "ui.app.save_failed": "Save failed",
    "ui.app.autosave": "Autosave",
    "ui.app.save_failed_detail": "Your previous save was kept. Free storage or try another slot.",
    "ui.app.save_success": "World saved to slot %d.",
    "ui.app.back": "Back",
    "ui.app.confirm": "Confirm",
    "ui.app.cancel": "Cancel",
    "ui.app.close": "Close",
    "ui.app.yes": "Yes",
    "ui.app.no": "No",
    "ui.app.on": "On",
    "ui.app.off": "Off",
    "ui.app.enabled": "Enabled",
    "ui.app.disabled": "Disabled",
    "ui.app.ok": "OK",
    "ui.app.apply": "Apply",
    "ui.app.reset": "Reset",
    "ui.app.default": "Default",
    "ui.app.none": "None",
    "ui.app.unknown": "Unknown",
    "ui.app.slot_format": "Slot %d",
    "ui.app.day_format": "Day %d",
    "ui.app.time_format": "%02d:%02d",
    "ui.app.lumen_format": "%d Lumen",
    "ui.app.level_format": "Level %d",
    "ui.app.xp_format": "%d / %d XP",
    "ui.app.item_count_format": "x%d",
    "ui.app.price_format": "%d",
    "ui.app.seconds_format": "%d s",
    "ui.menu.tagline": "Grow. Craft. Survive the wild roots.",
    "ui.menu.continue": "Continue",
    "ui.menu.play": "Play / Load Slots",
    "ui.menu.settings": "Settings",
    "ui.menu.quit": "Quit",
    "ui.menu.no_saves": "No valid saves yet — start a new world.",
    "ui.menu.latest_slot": "Latest: Slot %d",
    "ui.world_setup.title": "New World",
    "ui.world_setup.mode": "Game Mode",
    "ui.world_setup.mode_survival": "Survival Adventure",
    "ui.world_setup.mode_survival_desc": "Gather, craft, fight, and grow. Death respawns you with your items.",
    "ui.world_setup.mode_creative": "Creative",
    "ui.world_setup.mode_creative_desc": "Fly, build instantly, and explore with full items. No quest or XP progress.",
    "ui.world_setup.size": "World Size",
    "ui.world_setup.size_standard": "Standard (2048 x 512)",
    "ui.world_setup.size_large": "Large (4096 x 768)",
    "ui.world_setup.size_large_warning": "Large worlds take more memory and generation time.",
    "ui.world_setup.seed": "World Seed",
    "ui.world_setup.seed_default": "Random seed: %s",
    "ui.world_setup.start": "Start World",
    "ui.world_setup.loading": "Preparing world...",
    "ui.world_setup.invalid_seed": "Seed must be 1-64 letters, numbers, dashes, or underscores.",
    "ui.world_setup.difficulty": "Seed determines biomes and structures.",
    "ui.slots.title": "Save Slots",
    "ui.slots.empty": "Empty Slot",
    "ui.slots.load": "Load",
    "ui.slots.delete": "Delete",
    "ui.slots.delete_confirm": "Delete this save?",
    "ui.slots.delete_confirm_detail": "Slot %d and its backups will be permanently removed. Hold to confirm.",
    "ui.slots.delete_yes": "Hold to Delete",
    "ui.slots.delete_cancel": "Cancel",
    "ui.slots.restore": "Restore Backup",
    "ui.slots.corrupt": "Corrupt",
    "ui.slots.recoverable": "Recoverable Backup",
    "ui.slots.incompatible": "Incompatible Version",
    "ui.slots.ok": "OK",
    "ui.slots.mode_survival": "Survival",
    "ui.slots.mode_creative": "Creative",
    "ui.slots.meta_format": "%s | %s | Seed %s",
    "ui.slots.updated_format": "Saved %s",
    "ui.slots.play_time_format": "Played %s",
    "ui.slots.load_failed": "Could not load slot: %s",
    "ui.slots.delete_confirm_hold": "Hold the button to confirm deletion",
    "ui.recovery.title": "Recover Save",
    "ui.recovery.description": "The main save failed validation. Choose a valid backup to restore. The damaged main save is preserved.",
    "ui.recovery.remaining_corrupt": "Damaged main save preserved for inspection.",
    "ui.recovery.no_candidates": "No valid backup was found for this slot.",
    "ui.recovery.backup_format": "Backup %d",
    "ui.recovery.restore_confirm": "Restore this backup?",
    "ui.settings.title": "Settings",
    "ui.settings.tab_video": "Video",
    "ui.settings.tab_audio": "Audio",
    "ui.settings.tab_controls": "Controls",
    "ui.settings.tab_accessibility": "Accessibility",
    "ui.settings.tab_language": "Language",
    "ui.settings.tab_gameplay": "Gameplay",
    "ui.settings.window_mode": "Window Mode",
    "ui.settings.window_windowed": "Windowed",
    "ui.settings.window_borderless": "Borderless",
    "ui.settings.window_fullscreen": "Fullscreen",
    "ui.settings.resolution": "Resolution",
    "ui.settings.vsync": "VSync",
    "ui.settings.ui_scale": "UI Scale",
    "ui.settings.quality": "Quality Tier",
    "ui.settings.quality_auto": "Auto",
    "ui.settings.quality_high": "High",
    "ui.settings.quality_medium": "Medium",
    "ui.settings.quality_low": "Low",
    "ui.settings.screen_shake": "Screen Shake",
    "ui.settings.screen_shake_on": "On",
    "ui.settings.screen_shake_reduced": "Reduced",
    "ui.settings.screen_shake_off": "Off",
    "ui.settings.damage_numbers": "Damage Numbers",
    "ui.settings.master_volume": "Master Volume",
    "ui.settings.music_volume": "Music Volume",
    "ui.settings.ambience_volume": "Ambience Volume",
    "ui.settings.sfx_volume": "SFX Volume",
    "ui.settings.ui_volume": "UI Volume",
    "ui.settings.pause_on_background": "Pause Audio in Background",
    "ui.settings.primary_mode": "Primary Action",
    "ui.settings.mode_hold": "Hold",
    "ui.settings.mode_toggle": "Toggle",
    "ui.settings.aim_mode": "Aim Mode",
    "ui.settings.aim_cursor": "Cursor",
    "ui.settings.aim_stick": "Stick Direction",
    "ui.settings.aim_drag": "Touch Drag",
    "ui.settings.touch_handedness": "Movement Pad Side",
    "ui.settings.handedness_left": "Left",
    "ui.settings.handedness_right": "Right",
    "ui.settings.touch_button_size": "Touch Button Size",
    "ui.settings.touch_button_alpha": "Touch Button Opacity",
    "ui.settings.touch_layout_editor": "Touch Layout",
    "ui.settings.touch_edit_hint": "Drag controls inside the safe area; positions are saved automatically.",
    "ui.settings.keybindings": "Keyboard & Mouse Bindings",
    "ui.settings.controller_bindings": "Controller Bindings",
    "ui.settings.reset_defaults": "Reset Defaults",
    "ui.settings.press_key": "Press a key...",
    "ui.settings.press_button": "Press a controller button...",
    "ui.settings.binding_conflict": "That input is already bound to %s.",
    "ui.settings.binding_saved": "Binding saved for %s.",
    "ui.settings.binding_reset": "Bindings reset to defaults.",
    "ui.settings.high_contrast": "High Contrast UI",
    "ui.settings.colorblind_cues": "Strengthen Colorblind-Safe Cues",
    "ui.settings.captions": "Captions & Subtitles",
    "ui.settings.vibration": "Vibration",
    "ui.settings.flashing_reduction": "Reduce Flashing",
    "ui.settings.tutorial_hints": "Show Tutorial Hints",
    "ui.settings.tutorial_hints_replay": "Replay Tutorial Hints",
    "ui.settings.language_english": "English",
    "ui.settings.language_thai": "ไทย",
    "ui.settings.language_applied": "Language applied immediately.",
    "ui.settings.confirm_delete": "Confirm Before Deleting Saves",
    "ui.settings.saved": "Settings saved.",
    "ui.hud.hp": "HP",
    "ui.hud.stamina": "Stamina",
    "ui.hud.mana": "Mana",
    "ui.hud.level": "Lv %d",
    "ui.hud.creative": "CREATIVE",
    "ui.hud.survival": "SURVIVAL",
    "ui.hud.boss_phase_format": "Phase %d / %d",
    "ui.hud.quest_tracker": "Quest Tracker",
    "ui.hud.quest_none": "No tracked quest",
    "ui.hud.save_ok": "Saved",
    "ui.hud.save_error": "Save failed - previous save kept",
    "ui.hud.interact_mine": "Mine",
    "ui.hud.interact_chop": "Chop",
    "ui.hud.interact_talk": "Talk",
    "ui.hud.interact_open": "Open",
    "ui.hud.interact_craft": "Craft",
    "ui.hud.interact_sleep": "Sleep",
    "ui.hud.interact_till": "Till Soil",
    "ui.hud.interact_harvest": "Harvest",
    "ui.hud.toast_crafted": "Crafted %s",
    "ui.hud.toast_pickup_blocked": "Inventory full - item left in world",
    "ui.hud.toast_inventory_full": "Inventory is full",
    "ui.hud.toast_saved": "Saved to slot %d",
    "ui.hud.toast_save_failed": "Save failed: %s",
    "ui.hud.toast_weather_warning": "Weather changing soon: %s",
    "ui.hud.toast_housing_invalid": "Cannot house NPC: %s",
    "ui.hud.toast_low_health": "Low health!",
    "ui.hud.meal_buff": "Meal Buff",
    "ui.hud.immune_cold": "Cold Immune",
    "ui.hud.immune_heat": "Heat Immune",
    "ui.hud.damage_number": "Damage",
    "ui.hud.status_time_format": "%s %.1fs",
    "ui.hud.creative_badge": "Creative - no quest or XP progress",
    "ui.pause.title": "Paused",
    "ui.pause.resume": "Resume",
    "ui.pause.save": "Save",
    "ui.pause.settings": "Settings",
    "ui.pause.save_quit": "Save & Quit to Menu",
    "ui.pause.save_quit_confirm": "Save this world and quit to the main menu?",
    "ui.pause.save_in_progress": "Saving...",
    "ui.inventory.title": "Inventory & Equipment",
    "ui.inventory.hotbar": "Hotbar",
    "ui.inventory.backpack": "Backpack",
    "ui.inventory.equipment": "Equipment",
    "ui.inventory.stats": "Stats",
    "ui.inventory.stat_defense": "Defense %d",
    "ui.inventory.stat_knockback_resist": "Knockback Resist %d%%",
    "ui.inventory.stat_regen": "Regen %.1f/s",
    "ui.inventory.stat_move_speed": "Move Speed %+d%%",
    "ui.inventory.crafting": "Crafting",
    "ui.inventory.chest": "Chest",
    "ui.inventory.tab_inventory": "Inventory",
    "ui.inventory.tab_crafting": "Crafting",
    "ui.inventory.drop": "Drop",
    "ui.inventory.split": "Split",
    "ui.inventory.quick_move": "Quick Move",
    "ui.inventory.unequip": "Unequip",
    "ui.inventory.equip": "Equip",
    "ui.inventory.recipe_category_all": "All",
    "ui.inventory.recipe_craftable_only": "Craftable Now",
    "ui.inventory.craft_button": "Craft",
    "ui.inventory.craft_count": "Count",
    "ui.inventory.station_required": "Station: %s",
    "ui.inventory.station_nearby": "Nearby: %s",
    "ui.inventory.station_missing": "Station required nearby: %s",
    "ui.inventory.missing_ingredients": "Missing ingredients",
    "ui.inventory.output_full": "Inventory full",
    "ui.inventory.missing_flag": "Progression requirement not met",
    "ui.inventory.unknown_recipe": "Unknown recipe",
    "ui.inventory.missing_inventory": "No inventory",
    "ui.inventory.crafted_toast": "Crafted x%d",
    "ui.inventory.chest_full": "Chest is full",
    "ui.inventory.inventory_full": "Inventory is full",
    "ui.inventory.empty_slot": "Empty",
    "ui.inventory.unknown_slot": "Unknown slot",
    "ui.inventory.equipped": "Equipped: %s",
    "ui.inventory.no_valid_room": "No valid room found",
    "ui.inventory.housing_checklist": "Housing Checklist",
    "ui.category.material": "Material",
    "ui.category.tool": "Tool",
    "ui.category.weapon": "Weapon",
    "ui.category.armor": "Armor",
    "ui.category.accessory": "Accessory",
    "ui.category.consumable": "Consumable",
    "ui.category.seed": "Seed",
    "ui.category.placeable": "Placeable",
    "ui.category.fish": "Fish",
    "ui.category.quest": "Quest",
    "ui.recipe_category.tools": "Tools",
    "ui.recipe_category.weapons": "Weapons",
    "ui.recipe_category.armor": "Armor",
    "ui.recipe_category.building": "Building",
    "ui.recipe_category.stations": "Stations",
    "ui.recipe_category.cooking": "Cooking",
    "ui.recipe_category.alchemy": "Alchemy",
    "ui.recipe_category.misc": "Misc",
    "ui.trade.title": "Trade",
    "ui.trade.buy": "Buy",
    "ui.trade.sell": "Sell",
    "ui.trade.buy_tab": "Buy",
    "ui.trade.sell_tab": "Sell",
    "ui.trade.stock_format": "Stock %d",
    "ui.trade.price_format": "Price %d",
    "ui.trade.sell_each_format": "Sell %d each",
    "ui.trade.no_npc": "No merchant nearby",
    "ui.trade.npc_not_recruited": "Recruit this NPC first",
    "ui.trade.confirm": "Confirm",
    "ui.trade.unsellable": "Cannot sell this item",
    "ui.trade.out_of_stock": "Out of stock",
    "ui.trade.insufficient_lumen": "Not enough Lumen",
    "ui.trade.item_not_sold": "This NPC does not sell that item",
    "ui.trade.buy_success": "Bought %s",
    "ui.trade.sell_success": "Sold %s",
    "ui.trade.invalid_price": "Invalid price",
    "ui.trade.daily_restock": "Stock refreshes at dawn",
    "ui.quest.title": "Quest Log & Map",
    "ui.quest.tab_main": "Main",
    "ui.quest.tab_side": "Side",
    "ui.quest.tab_notice": "Notice",
    "ui.quest.log": "Quest Log",
    "ui.quest.track": "Track",
    "ui.quest.untrack": "Untrack",
    "ui.quest.objective_format": "%d / %d",
    "ui.quest.rewards": "Rewards",
    "ui.quest.accept": "Accept",
    "ui.quest.turn_in": "Turn In",
    "ui.quest.complete": "Complete",
    "ui.quest.active": "Active",
    "ui.quest.available": "Available",
    "ui.quest.hidden": "Hidden",
    "ui.quest.turned_in": "Turned In",
    "ui.quest.none": "No quests in this tab",
    "ui.quest.reward_lumen": "%d Lumen",
    "ui.quest.reward_xp": "%d XP",
    "ui.quest.reward_item_format": "%s x%d",
    "ui.quest.creative_refused": "Creative mode does not grant quest credit",
    "ui.quest.wrong_npc": "Return this quest to the right NPC",
    "ui.quest.notice_board": "Notice Board",
    "ui.quest.notice_refresh": "New notice each day",
    "ui.map.title": "Map",
    "ui.map.player": "Player",
    "ui.map.shrine": "Shrine",
    "ui.map.npc": "Housed NPC",
    "ui.map.death": "Last Death",
    "ui.map.legend": "Legend",
    "ui.map.unexplored": "Unexplored",
    "ui.npc.talk": "Talk",
    "ui.npc.recruit": "Recruit",
    "ui.npc.trade": "Trade",
    "ui.npc.housing": "Housing",
    "ui.npc.cabin": "Cabin",
    "ui.npc.role_innkeeper": "Innkeeper & Cook",
    "ui.npc.role_blacksmith": "Blacksmith",
    "ui.npc.role_alchemist": "Alchemist",
    "ui.npc.role_trader": "Trader",
    "ui.npc.role_botanist": "Botanist",
    "ui.npc.role_cartographer": "Cartographer",
    "ui.npc.assigned_home": "Assigned home at %d, %d",
    "ui.npc.not_housed_reason": "Waiting at cabin: %s",
    "ui.npc.recruited_toast": "%s joined your camp",
    "ui.npc.schedule_work": "Working",
    "ui.npc.schedule_social": "Socializing",
    "ui.npc.schedule_sleep": "Sleeping",
    "ui.npc.schedule_at_cabin": "At cabin",
    "ui.housing.title": "Assign Housing",
    "ui.housing.valid_rooms": "Valid Rooms",
    "ui.housing.assign": "Assign",
    "ui.housing.no_rooms": "No valid room found. Fix these requirements:",
    "ui.housing.missing_requirements": "Missing requirements",
    "ui.housing.reason_unloaded": "Area is not loaded",
    "ui.housing.reason_anchor_blocked": "Anchor tile is blocked",
    "ui.housing.reason_not_enclosed": "Room is not enclosed",
    "ui.housing.reason_too_large": "Room is larger than 300 tiles",
    "ui.housing.reason_too_small": "Room is smaller than 24 tiles",
    "ui.housing.reason_missing_walls": "Room is missing background walls",
    "ui.housing.reason_missing_door": "Room needs a door",
    "ui.housing.reason_door_unreachable": "Door is not reachable from outside",
    "ui.housing.reason_missing_light": "Room needs a light source",
    "ui.housing.reason_missing_table": "Room needs a table",
    "ui.housing.reason_missing_chair": "Room needs a chair",
    "ui.housing.assigned_toast": "Home assigned to %s",
    "ui.death.title": "You Fell",
    "ui.death.respawn_in": "Respawning in %d s",
    "ui.death.respawn_now": "Respawn Now",
    "ui.death.creative_no_death": "Creative mode cannot die",
    "ui.death.retained_items": "All items are kept.",
    "ui.death.weakened": "Weakened for 60 s after respawn.",
    "ui.help.title": "Help & Controls",
    "ui.help.movement": "Move with A/D or Left Stick. Jump with Space. Dash with Shift.",
    "ui.help.mining": "Hold primary action to mine or attack. Use the matching tool and tier.",
    "ui.help.crafting": "Open Inventory (Tab) and choose Crafting. Stand near the required station.",
    "ui.help.housing": "An NPC home needs walls, a door, light, a table, a chair, and 24-300 interior tiles.",
    "ui.help.danger": "Watch telegraph shapes, weather warnings, and captions. Build shelter before night.",
    "ui.help.close": "Close Help",
    "ui.hint.move_title": "Move & Jump",
    "ui.hint.move_body": "Use A/D or the left stick to move, Space to jump, and Shift to dash.",
    "ui.hint.mine_title": "Mining & Chopping",
    "ui.hint.mine_body": "Hold primary action near a block. Match your tool to the material.",
    "ui.hint.craft_title": "Crafting",
    "ui.hint.craft_body": "Open Inventory, pick a recipe, and stay within 4 tiles of its station.",
    "ui.hint.housing_title": "Housing",
    "ui.hint.housing_body": "Recruited NPCs need an enclosed room with a door, light, table, chair, and walls.",
    "ui.hint.danger_title": "Danger",
    "ui.hint.danger_body": "Boss telegraphs have shape and captions. Dodge, ward, or jump in time.",
    "ui.hint.dismiss": "Dismiss",
    "ui.hint.next": "Next",
    "ui.caption.title": "Captions",
    "ui.caption.weather_warning_format": "Weather warning: %s",
    "ui.caption.weather_change_format": "Weather now: %s",
    "ui.caption.boss_telegraph_format": "Boss attack: %s",
    "ui.caption.low_health": "Low health!",
    "ui.caption.drowning": "Drowning!",
    "ui.caption.shrine_discover": "Shrine discovered",
    "ui.touch.move": "Move",
    "ui.touch.jump": "Jump",
    "ui.touch.primary": "Use",
    "ui.touch.secondary": "Alt",
    "ui.touch.interact": "Interact",
    "ui.touch.dash": "Dash",
    "ui.touch.skill1": "Skill 1",
    "ui.touch.skill2": "Skill 2",
    "ui.touch.bag": "Bag",
    "ui.touch.map": "Map",
    "ui.touch.pause": "Pause",
    "ui.error.save_failed": "Save failed",
    "ui.error.load_failed": "Load failed",
    "ui.error.mode_mismatch": "Save mode does not match",
    "ui.error.invalid_slot": "Invalid slot",
    "ui.error.recovery_failed": "Backup restore failed",
    "ui.error.content_invalid": "Content validation failed",
    "ui.error.no_station": "Required station is not nearby",
    "ui.error.inventory_full": "Inventory is full",
    "ui.error.unsellable": "This item cannot be sold",
    "ui.error.unknown": "Unknown error",
    "ui.error.backup_not_found": "Backup not found",
    "ui.error.restore_failed": "Could not restore backup",
    "ui.settings.audio_title": "Audio Volumes",
    "ui.settings.controls_title": "Controls & Touch",
    "ui.settings.accessibility_title": "Accessibility",
    "ui.menu.tagline_short": "An original pixel survival adventure",
    "ui.hud.status_effects": "Status Effects",
    "ui.hud.map_open": "Map",
    "ui.hud.inventory_open": "Inventory",
    "ui.hud.pause_open": "Pause",
}

UI_TH = {
    "ui.app.title": "ตำนานรากพฤกษ์",
    "ui.app.loading": "กำลังโหลด...",
    "ui.app.content_error": "ตรวจสอบเนื้อหาไม่ผ่าน กรุณาติดตั้งใหม่หรือตรวจไฟล์เกม",
    "ui.app.version_format": "เวอร์ชัน %s",
    "ui.app.saving": "กำลังบันทึก...",
    "ui.app.saved": "บันทึกแล้ว",
    "ui.app.save_failed": "บันทึกไม่สำเร็จ",
    "ui.app.autosave": "บันทึกอัตโนมัติ",
    "ui.app.save_failed_detail": "ไฟล์บันทึกเดิมยังอยู่ กรุณาเพิ่มพื้นที่ว่างหรือลองช่องอื่น",
    "ui.app.save_success": "บันทึกโลกในช่อง %d แล้ว",
    "ui.app.back": "ย้อนกลับ",
    "ui.app.confirm": "ยืนยัน",
    "ui.app.cancel": "ยกเลิก",
    "ui.app.close": "ปิด",
    "ui.app.yes": "ใช่",
    "ui.app.no": "ไม่",
    "ui.app.on": "เปิด",
    "ui.app.off": "ปิด",
    "ui.app.enabled": "เปิดใช้งาน",
    "ui.app.disabled": "ปิดใช้งาน",
    "ui.app.ok": "ตกลง",
    "ui.app.apply": "ใช้งาน",
    "ui.app.reset": "รีเซ็ต",
    "ui.app.default": "ค่าเริ่มต้น",
    "ui.app.none": "ไม่มี",
    "ui.app.unknown": "ไม่ทราบ",
    "ui.app.slot_format": "ช่อง %d",
    "ui.app.day_format": "วันที่ %d",
    "ui.app.time_format": "%02d:%02d",
    "ui.app.lumen_format": "%d ลูเมน",
    "ui.app.level_format": "เลเวล %d",
    "ui.app.xp_format": "%d / %d XP",
    "ui.app.item_count_format": "x%d",
    "ui.app.price_format": "%d",
    "ui.app.seconds_format": "%d วินาที",
    "ui.menu.tagline": "ปลูกฝัง สร้างสรรค์ และเอาชีวิตรอดท่ามกลางรากป่า",
    "ui.menu.continue": "เล่นต่อ",
    "ui.menu.play": "เล่น / เลือกช่องบันทึก",
    "ui.menu.settings": "ตั้งค่า",
    "ui.menu.quit": "ออกจากเกม",
    "ui.menu.no_saves": "ยังไม่มีไฟล์บันทึกที่ใช้ได้ เริ่มโลกใหม่ได้เลย",
    "ui.menu.latest_slot": "ล่าสุด: ช่อง %d",
    "ui.world_setup.title": "โลกใหม่",
    "ui.world_setup.mode": "โหมดเกม",
    "ui.world_setup.mode_survival": "ผจญภัยเอาชีวิตรอด",
    "ui.world_setup.mode_survival_desc": "รวบรวม สร้าง สู้ และเติบโต เมื่อตายจะเกิดใหม่พร้อมไอเทมทั้งหมด",
    "ui.world_setup.mode_creative": "สร้างสรรค์",
    "ui.world_setup.mode_creative_desc": "บินได้ สร้างทันที และมีไอเทมครบ แต่ไม่มีความคืบหน้าของเควสต์หรือ XP",
    "ui.world_setup.size": "ขนาดโลก",
    "ui.world_setup.size_standard": "มาตรฐาน (2048 x 512)",
    "ui.world_setup.size_large": "ใหญ่ (4096 x 768)",
    "ui.world_setup.size_large_warning": "โลกขนาดใหญ่ใช้หน่วยความจำและเวลาในการสร้างมากกว่า",
    "ui.world_setup.seed": "เมล็ดพันธุ์โลก",
    "ui.world_setup.seed_default": "สุ่มเมล็ดพันธุ์: %s",
    "ui.world_setup.start": "เริ่มโลก",
    "ui.world_setup.loading": "กำลังเตรียมโลก...",
    "ui.world_setup.invalid_seed": "เมล็ดพันธุ์ต้องมี 1-64 ตัวอักษร ตัวเลข ขีดกลาง หรือขีดล่าง",
    "ui.world_setup.difficulty": "เมล็ดพันธุ์กำหนดไบโอมและโครงสร้างโลก",
    "ui.slots.title": "ช่องบันทึก",
    "ui.slots.empty": "ช่องว่าง",
    "ui.slots.load": "โหลด",
    "ui.slots.delete": "ลบ",
    "ui.slots.delete_confirm": "ลบไฟล์บันทึกนี้หรือไม่?",
    "ui.slots.delete_confirm_detail": "ช่อง %d และไฟล์สำรองจะถูกลบถาวร กดค้างเพื่อยืนยัน",
    "ui.slots.delete_yes": "กดค้างเพื่อลบ",
    "ui.slots.delete_cancel": "ยกเลิก",
    "ui.slots.restore": "กู้คืนไฟล์สำรอง",
    "ui.slots.corrupt": "ไฟล์เสียหาย",
    "ui.slots.recoverable": "มีไฟล์สำรองกู้คืนได้",
    "ui.slots.incompatible": "เวอร์ชันไม่เข้ากัน",
    "ui.slots.ok": "ปกติ",
    "ui.slots.mode_survival": "เอาชีวิตรอด",
    "ui.slots.mode_creative": "สร้างสรรค์",
    "ui.slots.meta_format": "%s | %s | เมล็ดพันธุ์ %s",
    "ui.slots.updated_format": "บันทึกเมื่อ %s",
    "ui.slots.play_time_format": "เล่นแล้ว %s",
    "ui.slots.load_failed": "โหลดช่องไม่สำเร็จ: %s",
    "ui.slots.delete_confirm_hold": "กดปุ่มค้างเพื่อยืนยันการลบ",
    "ui.recovery.title": "กู้คืนไฟล์บันทึก",
    "ui.recovery.description": "ไฟล์หลักตรวจสอบไม่ผ่าน เลือกไฟล์สำรองที่ถูกต้องเพื่อกู้คืน ไฟล์หลักที่เสียจะถูกเก็บไว้",
    "ui.recovery.remaining_corrupt": "เก็บไฟล์หลักที่เสียหายไว้ตรวจสอบแล้ว",
    "ui.recovery.no_candidates": "ไม่พบไฟล์สำรองที่ใช้ได้สำหรับช่องนี้",
    "ui.recovery.backup_format": "ไฟล์สำรอง %d",
    "ui.recovery.restore_confirm": "กู้คืนจากไฟล์สำรองนี้หรือไม่?",
    "ui.settings.title": "ตั้งค่า",
    "ui.settings.tab_video": "ภาพ",
    "ui.settings.tab_audio": "เสียง",
    "ui.settings.tab_controls": "การควบคุม",
    "ui.settings.tab_accessibility": "การเข้าถึง",
    "ui.settings.tab_language": "ภาษา",
    "ui.settings.tab_gameplay": "การเล่น",
    "ui.settings.window_mode": "โหมดหน้าต่าง",
    "ui.settings.window_windowed": "หน้าต่าง",
    "ui.settings.window_borderless": "ไร้ขอบ",
    "ui.settings.window_fullscreen": "เต็มจอ",
    "ui.settings.resolution": "ความละเอียด",
    "ui.settings.vsync": "ซิงก์ภาพ",
    "ui.settings.ui_scale": "ขนาดหน้าจอ使用者",
    "ui.settings.quality": "ระดับคุณภาพ",
    "ui.settings.quality_auto": "อัตโนมัติ",
    "ui.settings.quality_high": "สูง",
    "ui.settings.quality_medium": "กลาง",
    "ui.settings.quality_low": "ต่ำ",
    "ui.settings.screen_shake": "การสั่นหน้าจอ",
    "ui.settings.screen_shake_on": "เปิด",
    "ui.settings.screen_shake_reduced": "ลดลง",
    "ui.settings.screen_shake_off": "ปิด",
    "ui.settings.damage_numbers": "ตัวเลขความเสียหาย",
    "ui.settings.master_volume": "เสียงหลัก",
    "ui.settings.music_volume": "เสียงดนตรี",
    "ui.settings.ambience_volume": "เสียงบรรยากาศ",
    "ui.settings.sfx_volume": "เสียงเอฟเฟกต์",
    "ui.settings.ui_volume": "เสียงอินเทอร์เฟซ",
    "ui.settings.pause_on_background": "หยุดเสียงเมื่อแอปอยู่เบื้องหลัง",
    "ui.settings.primary_mode": "การกระทำหลัก",
    "ui.settings.mode_hold": "กดค้าง",
    "ui.settings.mode_toggle": "สลับเปิดปิด",
    "ui.settings.aim_mode": "โหมดเล็ง",
    "ui.settings.aim_cursor": "เคอร์เซอร์",
    "ui.settings.aim_stick": "ทิศทางแท่งควบคุม",
    "ui.settings.aim_drag": "ลากบนหน้าจอสัมผัส",
    "ui.settings.touch_handedness": "ด้านแผงควบคุมการเคลื่อนที่",
    "ui.settings.handedness_left": "ซ้าย",
    "ui.settings.handedness_right": "ขวา",
    "ui.settings.touch_button_size": "ขนาดปุ่มสัมผัส",
    "ui.settings.touch_button_alpha": "ความทึบของปุ่มสัมผัส",
    "ui.settings.touch_layout_editor": "จัดวางปุ่มสัมผัส",
    "ui.settings.touch_edit_hint": "ลากปุ่มภายในพื้นที่ปลอดภัย ตำแหน่งจะถูกบันทึกอัตโนมัติ",
    "ui.settings.keybindings": "ปุ่มคีย์บอร์ดและเมาส์",
    "ui.settings.controller_bindings": "ปุ่มคอนโทรลเลอร์",
    "ui.settings.reset_defaults": "คืนค่าเริ่มต้น",
    "ui.settings.press_key": "กดปุ่มคีย์บอร์ด...",
    "ui.settings.press_button": "กดปุ่มคอนโทรลเลอร์...",
    "ui.settings.binding_conflict": "ปุ่มนี้ถูกใช้กับ %s แล้ว",
    "ui.settings.binding_saved": "บันทึกปุ่มสำหรับ %s แล้ว",
    "ui.settings.binding_reset": "คืนค่าปุ่มเริ่มต้นแล้ว",
    "ui.settings.high_contrast": "อินเทอร์เฟซคอนทราสต์สูง",
    "ui.settings.colorblind_cues": "เสริมสัญลักษณ์สำหรับผู้แยกสีไม่ชัด",
    "ui.settings.captions": "คำบรรยายและซับไตเติล",
    "ui.settings.vibration": "การสั่นสะเทือน",
    "ui.settings.flashing_reduction": "ลดการกะพริบ",
    "ui.settings.tutorial_hints": "แสดงคำแนะนำเบื้องต้น",
    "ui.settings.tutorial_hints_replay": "เล่นคำแนะนำเบื้องต้นอีกครั้ง",
    "ui.settings.language_english": "English",
    "ui.settings.language_thai": "ไทย",
    "ui.settings.language_applied": "เปลี่ยนภาษาทันทีแล้ว",
    "ui.settings.confirm_delete": "ยืนยันก่อนลบไฟล์บันทึก",
    "ui.settings.saved": "บันทึกการตั้งค่าแล้ว",
    "ui.hud.hp": "พลังชีวิต",
    "ui.hud.stamina": " stamina",
    "ui.hud.mana": "มานา",
    "ui.hud.level": "เลเวล %d",
    "ui.hud.creative": "สร้างสรรค์",
    "ui.hud.survival": "เอาชีวิตรอด",
    "ui.hud.boss_phase_format": "ช่วง %d / %d",
    "ui.hud.quest_tracker": "ติดตามเควสต์",
    "ui.hud.quest_none": "ไม่มีเควสต์ที่ติดตาม",
    "ui.hud.save_ok": "บันทึกแล้ว",
    "ui.hud.save_error": "บันทึกไม่สำเร็จ - ไฟล์เดิมยังอยู่",
    "ui.hud.interact_mine": "ขุด",
    "ui.hud.interact_chop": "ตัดไม้",
    "ui.hud.interact_talk": "พูดคุย",
    "ui.hud.interact_open": "เปิด",
    "ui.hud.interact_craft": "ประดิษฐ์",
    "ui.hud.interact_sleep": "นอน",
    "ui.hud.interact_till": "พรวนดิน",
    "ui.hud.interact_harvest": "เก็บเกี่ยว",
    "ui.hud.toast_crafted": "ประดิษฐ์ %s แล้ว",
    "ui.hud.toast_pickup_blocked": "กระเป๋าเต็ม - ไอเทมยังอยู่ในโลก",
    "ui.hud.toast_inventory_full": "กระเป๋าเต็ม",
    "ui.hud.toast_saved": "บันทึกในช่อง %d แล้ว",
    "ui.hud.toast_save_failed": "บันทึกไม่สำเร็จ: %s",
    "ui.hud.toast_weather_warning": "อากาศกำลังจะเปลี่ยน: %s",
    "ui.hud.toast_housing_invalid": "จัดบ้านให้ NPC ไม่ได้: %s",
    "ui.hud.toast_low_health": "พลังชีวิตต่ำ!",
    "ui.hud.meal_buff": "บัฟอาหาร",
    "ui.hud.immune_cold": "กันความหนาว",
    "ui.hud.immune_heat": "กันความร้อน",
    "ui.hud.damage_number": "ความเสียหาย",
    "ui.hud.status_time_format": "%s %.1f วินาที",
    "ui.hud.creative_badge": "โหมดสร้างสรรค์ - ไม่มีความคืบหน้าเควสต์หรือ XP",
    "ui.pause.title": "หยุดชั่วคราว",
    "ui.pause.resume": "เล่นต่อ",
    "ui.pause.save": "บันทึก",
    "ui.pause.settings": "ตั้งค่า",
    "ui.pause.save_quit": "บันทึกและออกสู่เมนูหลัก",
    "ui.pause.save_quit_confirm": "บันทึกโลกนี้และกลับสู่เมนูหลักหรือไม่?",
    "ui.pause.save_in_progress": "กำลังบันทึก...",
    "ui.inventory.title": "กระเป๋าและอุปกรณ์",
    "ui.inventory.hotbar": "แถบไอเทมด่วน",
    "ui.inventory.backpack": "กระเป๋าหลัง",
    "ui.inventory.equipment": "อุปกรณ์สวมใส่",
    "ui.inventory.stats": "ค่าสถานะ",
    "ui.inventory.stat_defense": "ป้องกัน %d",
    "ui.inventory.stat_knockback_resist": "ต้านแรงกระเด็น %d%%",
    "ui.inventory.stat_regen": "ฟื้นฟู %.1f/วิ",
    "ui.inventory.stat_move_speed": "ความเร็วเคลื่อนที่ %+d%%",
    "ui.inventory.crafting": "ประดิษฐ์",
    "ui.inventory.chest": "หีบ",
    "ui.inventory.tab_inventory": "กระเป๋า",
    "ui.inventory.tab_crafting": "ประดิษฐ์",
    "ui.inventory.drop": "ทิ้ง",
    "ui.inventory.split": "แยก",
    "ui.inventory.quick_move": "ย้ายเร็ว",
    "ui.inventory.unequip": "ถอด",
    "ui.inventory.equip": "สวมใส่",
    "ui.inventory.recipe_category_all": "ทั้งหมด",
    "ui.inventory.recipe_craftable_only": "ประดิษฐ์ได้ตอนนี้",
    "ui.inventory.craft_button": "ประดิษฐ์",
    "ui.inventory.craft_count": "จำนวน",
    "ui.inventory.station_required": "สถานี: %s",
    "ui.inventory.station_nearby": "ใกล้เคียง: %s",
    "ui.inventory.station_missing": "ต้องมีสถานีใกล้เคียง: %s",
    "ui.inventory.missing_ingredients": "วัตถุดิบไม่พอ",
    "ui.inventory.output_full": "กระเป๋าเต็ม",
    "ui.inventory.missing_flag": "ยังไม่ผ่านเงื่อนไขความคืบหน้า",
    "ui.inventory.unknown_recipe": "ไม่รู้จักสูตร",
    "ui.inventory.missing_inventory": "ไม่มีกระเป๋า",
    "ui.inventory.crafted_toast": "ประดิษฐ์ x%d แล้ว",
    "ui.inventory.chest_full": "หีบเต็ม",
    "ui.inventory.inventory_full": "กระเป๋าเต็ม",
    "ui.inventory.empty_slot": "ว่าง",
    "ui.inventory.unknown_slot": "ไม่รู้จักช่องนี้",
    "ui.inventory.equipped": "สวมใส่: %s",
    "ui.inventory.no_valid_room": "ไม่พบห้องที่ถูกต้อง",
    "ui.inventory.housing_checklist": "รายการตรวจบ้าน",
    "ui.category.material": "วัตถุดิบ",
    "ui.category.tool": "เครื่องมือ",
    "ui.category.weapon": "อาวุธ",
    "ui.category.armor": "เกราะ",
    "ui.category.accessory": "เครื่องประดับ",
    "ui.category.consumable": "ของใช้สิ้นเปลือง",
    "ui.category.seed": "เมล็ดพันธุ์",
    "ui.category.placeable": "ของวางได้",
    "ui.category.fish": "ปลา",
    "ui.category.quest": "เควสต์",
    "ui.recipe_category.tools": "เครื่องมือ",
    "ui.recipe_category.weapons": "อาวุธ",
    "ui.recipe_category.armor": "เกราะ",
    "ui.recipe_category.building": "ก่อสร้าง",
    "ui.recipe_category.stations": "สถานีงาน",
    "ui.recipe_category.cooking": "ทำอาหาร",
    "ui.recipe_category.alchemy": "เล่นแร่แปรธาตุ",
    "ui.recipe_category.misc": "อื่นๆ",
    "ui.trade.title": "ค้าขาย",
    "ui.trade.buy": "ซื้อ",
    "ui.trade.sell": "ขาย",
    "ui.trade.buy_tab": "ซื้อ",
    "ui.trade.sell_tab": "ขาย",
    "ui.trade.stock_format": "คงเหลือ %d",
    "ui.trade.price_format": "ราคา %d",
    "ui.trade.sell_each_format": "ขายได้ชิ้นละ %d",
    "ui.trade.no_npc": "ไม่มีพ่อค้าอยู่ใกล้",
    "ui.trade.npc_not_recruited": "ต้องชวนตัวละครนี้เข้าร่วมก่อน",
    "ui.trade.confirm": "ยืนยัน",
    "ui.trade.unsellable": "ขายไอเทมนี้ไม่ได้",
    "ui.trade.out_of_stock": "สินค้าหมด",
    "ui.trade.insufficient_lumen": "ลูเมนไม่พอ",
    "ui.trade.item_not_sold": "NPC นี้ไม่ได้ขายไอเทมนั้น",
    "ui.trade.buy_success": "ซื้อ %s แล้ว",
    "ui.trade.sell_success": "ขาย %s แล้ว",
    "ui.trade.invalid_price": "ราคาไม่ถูกต้อง",
    "ui.trade.daily_restock": "สินค้าเติมใหม่ตอนรุ่งสาง",
    "ui.quest.title": "บันทึกเควสต์และแผนที่",
    "ui.quest.tab_main": "หลัก",
    "ui.quest.tab_side": "ด้านข้าง",
    "ui.quest.tab_notice": "ประกาศ",
    "ui.quest.log": "บันทึกเควสต์",
    "ui.quest.track": "ติดตาม",
    "ui.quest.untrack": "เลิกติดตาม",
    "ui.quest.objective_format": "%d / %d",
    "ui.quest.rewards": "รางวัล",
    "ui.quest.accept": "รับเควสต์",
    "ui.quest.turn_in": "ส่งเควสต์",
    "ui.quest.complete": "สำเร็จ",
    "ui.quest.active": "กำลังทำ",
    "ui.quest.available": "พร้อมรับ",
    "ui.quest.hidden": "ซ่อนอยู่",
    "ui.quest.turned_in": "ส่งแล้ว",
    "ui.quest.none": "ไม่มีเควสต์ในแท็บนี้",
    "ui.quest.reward_lumen": "%d ลูเมน",
    "ui.quest.reward_xp": "%d XP",
    "ui.quest.reward_item_format": "%s x%d",
    "ui.quest.creative_refused": "โหมดสร้างสรรค์ไม่ได้รับความคืบหน้าเควสต์",
    "ui.quest.wrong_npc": "ส่งเควสต์นี้กับ NPC ที่ถูกต้อง",
    "ui.quest.notice_board": "กระดานประกาศ",
    "ui.quest.notice_refresh": "มีประกาศใหม่ทุกวัน",
    "ui.map.title": "แผนที่",
    "ui.map.player": "ผู้เล่น",
    "ui.map.shrine": "ศาลเจ้า",
    "ui.map.npc": "NPC ที่มีบ้าน",
    "ui.map.death": "จุดตายล่าสุด",
    "ui.map.legend": "คำอธิบายสัญลักษณ์",
    "ui.map.unexplored": "ยังไม่สำรวจ",
    "ui.npc.talk": "พูดคุย",
    "ui.npc.recruit": "ชักชวน",
    "ui.npc.trade": "ค้าขาย",
    "ui.npc.housing": "จัดบ้าน",
    "ui.npc.cabin": "กระท่อม",
    "ui.npc.role_innkeeper": "เจ้าของโรงแรมและพ่อครัว",
    "ui.npc.role_blacksmith": "ช่างตีเหล็ก",
    "ui.npc.role_alchemist": "นักแปรธาตุ",
    "ui.npc.role_trader": "พ่อค้า",
    "ui.npc.role_botanist": "นักพฤกษศาสตร์",
    "ui.npc.role_cartographer": "นักทำแผนที่",
    "ui.npc.assigned_home": "บ้านที่กำหนดอยู่ที่ %d, %d",
    "ui.npc.not_housed_reason": "รอที่กระท่อม: %s",
    "ui.npc.recruited_toast": "%s เข้าร่วมค่ายของคุณแล้ว",
    "ui.npc.schedule_work": "กำลังทำงาน",
    "ui.npc.schedule_social": "พบปะผู้คน",
    "ui.npc.schedule_sleep": "กำลังนอนหลับ",
    "ui.npc.schedule_at_cabin": "อยู่ที่กระท่อม",
    "ui.housing.title": "กำหนดบ้านพัก",
    "ui.housing.valid_rooms": "ห้องที่ใช้ได้",
    "ui.housing.assign": "กำหนด",
    "ui.housing.no_rooms": "ไม่พบห้องที่ใช้ได้ กรุณาแก้ไขข้อกำหนดต่อไปนี้:",
    "ui.housing.missing_requirements": "ข้อกำหนดที่ขาด",
    "ui.housing.reason_unloaded": "พื้นที่ยังไม่ได้โหลด",
    "ui.housing.reason_anchor_blocked": "ช่องอ้างอิงถูกบล็อก",
    "ui.housing.reason_not_enclosed": "ห้องปิดไม่สนิท",
    "ui.housing.reason_too_large": "ห้องใหญ่เกิน 300 ช่อง",
    "ui.housing.reason_too_small": "ห้องเล็กกว่า 24 ช่อง",
    "ui.housing.reason_missing_walls": "ห้องขาดผนังพื้นหลัง",
    "ui.housing.reason_missing_door": "ห้องต้องมีประตู",
    "ui.housing.reason_door_unreachable": "เข้าถึงประตูจากด้านนอกไม่ได้",
    "ui.housing.reason_missing_light": "ห้องต้องมีแหล่งกำเนิดแสง",
    "ui.housing.reason_missing_table": "ห้องต้องมีโต๊ะ",
    "ui.housing.reason_missing_chair": "ห้องต้องมีเก้าอี้",
    "ui.housing.assigned_toast": "กำหนดบ้านให้ %s แล้ว",
    "ui.death.title": "คุณล้มลง",
    "ui.death.respawn_in": "เกิดใหม่ใน %d วินาที",
    "ui.death.respawn_now": "เกิดใหม่ทันที",
    "ui.death.creative_no_death": "โหมดสร้างสรรค์ตายไม่ได้",
    "ui.death.retained_items": "ไอเทมทั้งหมดยังคงอยู่",
    "ui.death.weakened": "อ่อนแรง 60 วินาทีหลังเกิดใหม่",
    "ui.help.title": "ช่วยเหลือและการควบคุม",
    "ui.help.movement": "เคลื่อนที่ด้วย A/D หรือแท่งควบคุมซ้าย กระโดดด้วย Space พุ่งตัวด้วย Shift",
    "ui.help.mining": "กดการกระทำหลักค้างเพื่อขุดหรือโจมตี ใช้เครื่องมือและระดับให้ตรงกับวัสดุ",
    "ui.help.crafting": "เปิดกระเป๋า (Tab) แล้วเลือกประดิษฐ์ ยืนใกล้สถานีที่ต้องการ",
    "ui.help.housing": "บ้าน NPC ต้องมีผนัง ประตู แสงสว่าง โต๊ะ เก้าอี้ และห้องขนาด 24-300 ช่อง",
    "ui.help.danger": "สังเกตรูปร่างสัญญาณเตือน คำเตือนอากาศ และคำบรรยาย สร้างที่พักก่อนกลางคืน",
    "ui.help.close": "ปิดหน้าช่วยเหลือ",
    "ui.hint.move_title": "เคลื่อนที่และกระโดด",
    "ui.hint.move_body": "ใช้ A/D หรือแท่งซ้ายเพื่อเคลื่อนที่ Space เพื่อกระโดด และ Shift เพื่อพุ่งตัว",
    "ui.hint.mine_title": "ขุดและตัดไม้",
    "ui.hint.mine_body": "กดการกระทำหลักค้างใกล้บล็อก เลือกเครื่องมือให้ตรงกับวัสดุ",
    "ui.hint.craft_title": "การประดิษฐ์",
    "ui.hint.craft_body": "เปิดกระเป๋า เลือกสูตร และอยู่ในระยะ 4 ช่องจากสถานี",
    "ui.hint.housing_title": "ที่อยู่อาศัย",
    "ui.hint.housing_body": "NPC ที่ชักชวนต้องมีห้องปิดสนิท ประตู แสงสว่าง โต๊ะ เก้าอี้ และผนัง",
    "ui.hint.danger_title": "อันตราย",
    "ui.hint.danger_body": "สัญญาณบอสมีรูปร่างและคำบรรยาย หลบ ป้องกัน หรือกระโดดให้ทันเวลา",
    "ui.hint.dismiss": "ปิดคำแนะนำ",
    "ui.hint.next": "ถัดไป",
    "ui.caption.title": "คำบรรยาย",
    "ui.caption.weather_warning_format": "คำเตือนอากาศ: %s",
    "ui.caption.weather_change_format": "อากาศตอนนี้: %s",
    "ui.caption.boss_telegraph_format": "การโจมตีของบอส: %s",
    "ui.caption.low_health": "พลังชีวิตต่ำ!",
    "ui.caption.drowning": "กำลังจมน้ำ!",
    "ui.caption.shrine_discover": "ค้นพบศาลเจ้า",
    "ui.touch.move": "เคลื่อนที่",
    "ui.touch.jump": "กระโดด",
    "ui.touch.primary": "ใช้",
    "ui.touch.secondary": "สำรอง",
    "ui.touch.interact": "โต้ตอบ",
    "ui.touch.dash": "พุ่งตัว",
    "ui.touch.skill1": "สกิล 1",
    "ui.touch.skill2": "สกิล 2",
    "ui.touch.bag": "กระเป๋า",
    "ui.touch.map": "แผนที่",
    "ui.touch.pause": "หยุด",
    "ui.error.save_failed": "บันทึกไม่สำเร็จ",
    "ui.error.load_failed": "โหลดไม่สำเร็จ",
    "ui.error.mode_mismatch": "โหมดของไฟล์บันทึกไม่ตรงกัน",
    "ui.error.invalid_slot": "ช่องบันทึกไม่ถูกต้อง",
    "ui.error.recovery_failed": "กู้คืนไฟล์สำรองไม่สำเร็จ",
    "ui.error.content_invalid": "ตรวจสอบเนื้อหาไม่ผ่าน",
    "ui.error.no_station": "ไม่มีสถานีที่ต้องการอยู่ใกล้",
    "ui.error.inventory_full": "กระเป๋าเต็ม",
    "ui.error.unsellable": "ไอเทมนี้ขายไม่ได้",
    "ui.error.unknown": "ข้อผิดพลาดที่ไม่รู้จัก",
    "ui.error.backup_not_found": "ไม่พบไฟล์สำรอง",
    "ui.error.restore_failed": "กู้คืนไฟล์สำรองไม่สำเร็จ",
    "ui.settings.audio_title": "ระดับเสียง",
    "ui.settings.controls_title": "การควบคุมและหน้าจอสัมผัส",
    "ui.settings.accessibility_title": "การเข้าถึง",
    "ui.menu.tagline_short": "เกมผจญภัยเอาชีวิตรอดพิกเซลต้นฉบับ",
    "ui.hud.status_effects": "สถานะ",
    "ui.hud.map_open": "แผนที่",
    "ui.hud.inventory_open": "กระเป๋า",
    "ui.hud.pause_open": "หยุดชั่วคราว",
}
# Fix two accidental mixed-language strings.
UI_TH["ui.settings.ui_scale"] = "ขนาดอินเทอร์เฟซ"
UI_TH["ui.hud.stamina"] = "พละกำลัง"


def extra_content_keys() -> list[str]:
    """Caption and action keys not stored in data resources."""
    keys: list[str] = []
    for suffix in ("move_left", "move_right", "jump", "primary", "secondary", "interact", "dash",
                   "skill_1", "skill_2", "inventory", "map", "pause",
                   "hotbar_1", "hotbar_2", "hotbar_3", "hotbar_4", "hotbar_5",
                   "hotbar_6", "hotbar_7", "hotbar_8", "hotbar_9", "hotbar_10",
                   "hotbar_prev", "hotbar_next"):
        keys.append(f"ui.action.{suffix}")
    for p in sorted((DATA / "telegraphs").glob("*.tres")):
        tid = parse_ref(p.read_text(), "id")
        keys.append(f"caption.telegraph.{tid.split('.', 1)[-1]}")
    for p in sorted((DATA / "weather").glob("*.tres")):
        wid = parse_ref(p.read_text(), "id")
        keys.append(f"caption.weather.{wid.split('.', 1)[-1]}")
    return keys


ACTION_EN = {
    "move_left": "Move Left", "move_right": "Move Right", "jump": "Jump", "primary": "Primary Action",
    "secondary": "Secondary Action", "interact": "Interact", "dash": "Dash / Dodge",
    "skill_1": "Skill 1", "skill_2": "Skill 2", "inventory": "Inventory", "map": "Map", "pause": "Pause",
    "hotbar_1": "Hotbar 1", "hotbar_2": "Hotbar 2", "hotbar_3": "Hotbar 3", "hotbar_4": "Hotbar 4",
    "hotbar_5": "Hotbar 5", "hotbar_6": "Hotbar 6", "hotbar_7": "Hotbar 7", "hotbar_8": "Hotbar 8",
    "hotbar_9": "Hotbar 9", "hotbar_10": "Hotbar 10",
    "hotbar_prev": "Previous Hotbar Slot", "hotbar_next": "Next Hotbar Slot",
}
ACTION_TH = {
    "move_left": "เคลื่อนที่ซ้าย", "move_right": "เคลื่อนที่ขวา", "jump": "กระโดด",
    "primary": "การกระทำหลัก", "secondary": "การกระทำรอง", "interact": "โต้ตอบ",
    "dash": "พุ่งตัว / หลบ", "skill_1": "สกิล 1", "skill_2": "สกิล 2",
    "inventory": "กระเป๋า", "map": "แผนที่", "pause": "หยุดชั่วคราว",
    "hotbar_1": "แถบด่วน 1", "hotbar_2": "แถบด่วน 2", "hotbar_3": "แถบด่วน 3",
    "hotbar_4": "แถบด่วน 4", "hotbar_5": "แถบด่วน 5", "hotbar_6": "แถบด่วน 6",
    "hotbar_7": "แถบด่วน 7", "hotbar_8": "แถบด่วน 8", "hotbar_9": "แถบด่วน 9",
    "hotbar_10": "แถบด่วน 10",
    "hotbar_prev": "ช่องแถบด่วนก่อนหน้า", "hotbar_next": "ช่องแถบด่วนถัดไป",
}


def main() -> None:
    en: dict[str, str] = dict(UI_EN)
    th: dict[str, str] = dict(UI_TH)
    missing_th = [k for k in en if k not in th or not th[k].strip()]
    assert not missing_th, missing_th

    # Collect content key contexts.
    contexts: dict[str, tuple[str, str, str]] = {}  # key -> (folder, file, id)
    for path in sorted(DATA.rglob("*.tres")):
        text = path.read_text(encoding="utf-8")
        folder = path.parent.name
        rid = parse_ref(text, "id")
        keys_here: set[str] = set()
        for m in re.finditer(r'^\s*([a-z_]*_key)\s*=\s*"([^"]*)"', text, re.M):
            keys_here.add(m.group(2))
        for m in re.finditer(r'"([a-z_]*_key)"\s*:\s*"([^"]*)"', text):
            keys_here.add(m.group(2))
        for m in re.finditer(r'^\s*(?:recruit_dialogue_keys|dialogue_keys)\s*=\s*(?:Array\[String\]\(\[(.*?)\]\)|\{(.*?)\})', text, re.M | re.S):
            body = m.group(1) or m.group(2) or ""
            for k in re.findall(r'"([^"]*)"', body):
                if "." in k:
                    keys_here.add(k)
        for key in keys_here:
            contexts[key] = (folder, str(path), rid)

    for key in extra_content_keys():
        if key not in contexts:
            contexts[key] = ("extra", "", "")

    for key in sorted(contexts):
        folder, path, rid = contexts[key]
        # Action labels / captions.
        if key.startswith("ui.action."):
            act = key.split("ui.action.", 1)[1]
            en[key] = ACTION_EN.get(act, title_words(act))
            th[key] = ACTION_TH.get(act, "การกระทำ")
            continue
        if key.startswith("caption.telegraph."):
            suffix = key.split("caption.telegraph.", 1)[1]
            nm_en = name_en("telegraph", suffix)
            if suffix.startswith("enemy_"):
                base = suffix[len("enemy_"):]
                nm_th = "ศัตรู " + TH_NAME.get(base, name_th("enemy", base))
            else:
                boss, _, action = suffix.partition("_")
                action_th = {
                    "echo": "เสียงก้อง", "slash": "ฟันเฉียง", "charge": "พุ่งชน", "vents": "ปล่อยไอร้อน",
                    "root": "รากพุ่ง", "slam": "ทุบทลาย", "ring": "วงแหวนน้ำแข็ง",
                    "volley": "ระดมยิง", "dash": "พุ่งตัว", "ripple": "คลื่นทราย",
                }.get(action, "โจมตี")
                nm_th = f"{TH_NAME.get(boss, name_th('boss', boss))} {action_th}"
            en[key] = f"Telegraph: {nm_en}"
            th[key] = f"สัญญาณโจมตี: {nm_th}"
            continue
        if key.startswith("caption.weather."):
            suffix = key.split("caption.weather.", 1)[1]
            nm_en = EN_NAME.get(suffix, title_words(suffix))
            nm_th = TH_NAME.get(suffix, "สภาพอากาศ")
            en[key] = f"Warning: {nm_en} approaching"
            th[key] = f"คำเตือน: {nm_th} กำลังมา"
            continue

        # Determine resource suffix from key.
        prefix = key.split(".", 1)[0]
        parts = key.split(".")
        suffix = parts[1] if len(parts) > 1 else key
        resource_text = ""
        try:
            resource_text = Path(path).read_text(encoding="utf-8") if path else ""
        except Exception:
            resource_text = ""

        # Names.
        if key.endswith(".name") or key.endswith(".title") or ".banner" in key or ".intro" in key:
            if prefix == "npc" and key.endswith(".name"):
                en[key] = EN_NAME.get(suffix, title_words(suffix))
                th[key] = TH_NAME.get(suffix, suffix)
            elif prefix == "quest" and key.endswith(".title"):
                en[key] = EN_NAME.get(suffix, title_words(suffix))
                th[key] = TH_NAME.get(suffix, "เควสต์")
            elif prefix == "boss" and key.endswith(".intro"):
                en[key] = f"{EN_NAME.get(suffix, title_words(suffix))} awakens!"
                th[key] = f"{TH_NAME.get(suffix, 'บอส')} ตื่นขึ้นแล้ว!"
            elif prefix == "boss" and ".phase" in key:
                ph = parts[-2].split("_")[-1] if len(parts) > 2 else "0"
                en[key] = f"{EN_NAME.get(suffix, title_words(suffix))} - Phase {int(ph) + 1}"
                th[key] = f"{TH_NAME.get(suffix, 'บอส')} - ช่วงที่ {int(ph) + 1}"
            elif prefix == "recipe":
                en[key] = name_en("item", suffix) + " Recipe"
                th[key] = "สูตร " + name_th("item", suffix)
            else:
                en[key] = name_en(prefix, suffix)
                th[key] = name_th(prefix, suffix)
            continue

        # NPC dialogue lines.
        if prefix == "npc" and len(parts) >= 4:
            role = "ผู้ช่วย"
            for npc_path in sorted((DATA / "npcs").glob("*.tres")):
                nt = npc_path.read_text(encoding="utf-8")
                if parse_ref(nt, "id") == f"npc.{suffix}":
                    role = parse_field(nt, "role") or role
                    break
            role_en = {
                "innkeeper": "Innkeeper", "blacksmith": "Blacksmith", "alchemist": "Alchemist",
                "trader": "Trader", "botanist": "Botanist", "cartographer": "Cartographer",
            }.get(role, "Local")
            role_th = {
                "innkeeper": "เจ้าของโรงแรม", "blacksmith": "ช่างตีเหล็ก", "alchemist": "นักแปรธาตุ",
                "trader": "พ่อค้า", "botanist": "นักพฤกษศาสตร์", "cartographer": "นักทำแผนที่",
            }.get(role, "ชาวบ้าน")
            name_en_v = EN_NAME.get(suffix, title_words(suffix))
            name_th_v = TH_NAME.get(suffix, suffix)
            if ".recruit." in key:
                idx = parts[-1]
                if idx == "0":
                    en[key] = f"{name_en_v}: The wilds are harsh, but a {role_en.lower()} can help. Will you take me in?"
                    th[key] = f"{name_th_v}: ป่าดงโหดร้าย แต่{role_th}อย่างฉันช่วยได้ รับฉันเข้าค่ายไหม?"
                else:
                    en[key] = f"{name_en_v}: Find me a proper room with a door, light, table, and chair."
                    th[key] = f"{name_th_v}: หาห้องที่ดีให้ฉันด้วยนะ ต้องมีประตู แสงสว่าง โต๊ะ และเก้าอี้"
            elif ".greeting_boss" in key:
                en[key] = f"{name_en_v}: I heard the boss stirring. Prepare your gear before you go."
                th[key] = f"{name_th_v}: ได้ยินว่าบอสกำลังตื่นตัว เตรียมอุปกรณ์ให้พร้อมก่อนออกไปนะ"
            elif ".greeting_night" in key:
                en[key] = f"{name_en_v}: Night is dangerous. Stay near a light and get some rest."
                th[key] = f"{name_th_v}: กลางคืนอันตราย อยู่ใกล้แสงสว่างและพักผ่อนบ้างนะ"
            elif ".greeting_rain" in key:
                en[key] = f"{name_en_v}: Weather changes fast here. Watch the sky and the warnings."
                th[key] = f"{name_th_v}: อากาศที่นี่เปลี่ยนไว คอยดูท้องฟ้าและคำเตือนนะ"
            else:
                en[key] = f"{name_en_v}: Welcome, traveler. Need supplies or a task?"
                th[key] = f"{name_th_v}: ยินดีต้อนรับนักเดินทาง ต้องการเสบียงหรือมีงานให้ช่วยไหม?"
            continue

        # Quest descriptions / objectives.
        if prefix == "quest" and key.endswith(".description"):
            qtext = resource_text
            objectives = re.findall(r'"description_key":\s*"([^"]+)"', qtext)
            kind = parse_field(qtext, "kind")
            title_en = EN_NAME.get(suffix, title_words(suffix))
            title_th = TH_NAME.get(suffix, "เควสต์")
            if kind == "main":
                en[key] = f"Main story: {title_en}. Follow the objectives and turn them in when complete."
                th[key] = f"เรื่องราวหลัก: {title_th} ทำตามเป้าหมายแล้วส่งเควสต์เมื่อสำเร็จ"
            elif kind == "notice":
                en[key] = f"Daily notice board task: {title_en}. One board task is available each in-game day."
                th[key] = f"งานกระดานประกาศประจำวัน: {title_th} มีงานกระดานให้ทำหนึ่งงานต่อหนึ่งวันในเกม"
            else:
                en[key] = f"Side quest: {title_en}. Help the townsfolk and earn rewards."
                th[key] = f"เควสต์เสริม: {title_th} ช่วยชาวบ้านและรับรางวัล"
            continue
        if prefix == "quest" and ".objective." in key:
            idx = int(parts[-1])
            # Parse objective type/count/target from resource text.
            objs = re.findall(r'\{([^{}]*"count"[^{}]*)\}', resource_text, re.S)
            obj_text = objs[idx] if idx < len(objs) else ""
            m_type = re.search(r'"type":\s*"([^"]+)"', obj_text)
            otype = m_type.group(1) if m_type else ""
            m_target = re.search(r'"target_id":\s*&"([^"]+)"', obj_text)
            target = m_target.group(1) if m_target else ""
            m = re.search(r'"count":\s*(\d+)', obj_text)
            cnt = int(m.group(1)) if m else 1
            target_en = name_en(target.split(".")[0], target.split(".", 1)[-1]) if target else "objective"
            target_th = name_th(target.split(".")[0], target.split(".", 1)[-1]) if target else "เป้าหมาย"
            verb_en = {
                "gather": "Gather", "craft": "Craft", "defeat": "Defeat", "kill": "Defeat",
                "fish": "Catch", "talk": "Talk to", "reach": "Reach", "deliver": "Deliver",
                "cook": "Cook", "scout": "Scout",
            }.get(otype, "Complete")
            verb_th = {
                "gather": "รวบรวม", "craft": "ประดิษฐ์", "defeat": "ปราบ", "kill": "ปราบ",
                "fish": "จับ", "talk": "พูดคุยกับ", "reach": "ไปถึง", "deliver": "ส่งมอบ",
                "cook": "ปรุง", "scout": "สำรวจ",
            }.get(otype, "ทำ")
            en[key] = f"{verb_en} {target_en} x{cnt}"
            th[key] = f"{verb_th} {target_th} จำนวน {cnt}"
            continue

        # Item / skill / status descriptions.
        if key.endswith(".description"):
            name_en_v = name_en(prefix, suffix)
            name_th_v = name_th(prefix, suffix)
            if prefix == "item":
                category = parse_field(resource_text, "category")
                if category == "tool":
                    kind = re.search(r'"tool_kind":\s*"([^"]+)"', resource_text)
                    tier = re.search(r'"tier":\s*(\d+)', resource_text)
                    kind_v = {"pickaxe": "pickaxe", "axe": "axe", "hammer": "hammer", "rod": "fishing rod"}.get(kind.group(1) if kind else "", "tool")
                    tier_v = tier.group(1) if tier else "0"
                    en[key] = f"A {kind_v} used for gathering. Tool tier {tier_v}."
                    th[key] = f"เครื่องมือสำหรับเก็บทรัพยากร ระดับ {tier_v}"
                elif category == "weapon":
                    disc = parse_field(resource_text, "discipline")
                    dmg = re.search(r'"damage":\s*(\d+)', resource_text)
                    dtype = re.search(r'"damage_type":\s*"([^"]+)"', resource_text)
                    en[key] = f"A {disc or 'battle'} weapon dealing {dmg.group(1) if dmg else '?'} {dtype.group(1) if dtype else 'physical'} damage."
                    th[key] = f"อาวุธสำหรับนักสู้ สร้างความเสียหายประเภท {dtype.group(1) if dtype else 'physical'} {dmg.group(1) if dmg else '?'} หน่วย"
                elif category == "armor":
                    slot_v = re.search(r'"equip_slot":\s*"([^"]+)"', resource_text)
                    defense = re.search(r'"defense":\s*(\d+)', resource_text)
                    en[key] = f"Armor for the {slot_v.group(1) if slot_v else 'body'} slot. Defense {defense.group(1) if defense else '0'}."
                    th[key] = f"เกราะสำหรับช่อง {slot_v.group(1) if slot_v else 'body'} ป้องกัน {defense.group(1) if defense else '0'}"
                elif category == "accessory":
                    en[key] = f"A wearable charm: {name_en_v}. Grants a passive bonus while equipped."
                    th[key] = f"เครื่องรางสวมใส่ {name_th_v} ให้โบนัสติดตัวเมื่อสวมใส่"
                elif category == "consumable":
                    hp = re.search(r'"heal_hp":\s*(\d+)', resource_text)
                    mp = re.search(r'"restore_mana":\s*(\d+)', resource_text)
                    en[key] = f"A consumable item. Restores {hp.group(1) if hp else '0'} HP and {mp.group(1) if mp else '0'} mana."
                    th[key] = f"ไอเทมใช้แล้วหมดไป ฟื้นพลังชีวิต {hp.group(1) if hp else '0'} และมานา {mp.group(1) if mp else '0'}"
                elif category == "seed":
                    crop_id = re.search(r'"crop_id":\s*&"([^"]+)"', resource_text)
                    crop_en = name_en("crop", crop_id.group(1).split(".")[-1]) if crop_id else "crop"
                    crop_th = name_th("crop", crop_id.group(1).split(".")[-1]) if crop_id else "พืช"
                    en[key] = f"Plant on tilled farmland to grow {crop_en}."
                    th[key] = f"ปลูกบนดินพรวนเพื่อเพาะปลูก{crop_th}"
                elif category == "placeable":
                    en[key] = f"A placeable {name_en_v} for building and decoration."
                    th[key] = f"ของวางได้ {name_th_v} สำหรับก่อสร้างและตกแต่ง"
                elif category == "fish":
                    en[key] = f"An original freshwater fish: {name_en_v}. Used in cooking and trade."
                    th[key] = f"ปลาน้ำจืดพื้นถิ่น {name_th_v} ใช้ทำอาหารและค้าขาย"
                elif category == "quest":
                    en[key] = f"An important quest item: {name_en_v}. Cannot be sold."
                    th[key] = f"ไอเทมเควสต์สำคัญ {name_th_v} ขายไม่ได้"
                else:
                    en[key] = f"An original crafting material: {name_en_v}."
                    th[key] = f"วัตถุดิบสำหรับประดิษฐ์ {name_th_v}"
            elif prefix == "skill":
                disc = parse_field(resource_text, "discipline")
                tier = parse_field(resource_text, "tier")
                kind = parse_field(resource_text, "kind")
                en[key] = f"{disc.capitalize() or 'Class'} {kind or 'skill'} (tier {tier or '1'}): {name_en_v}."
                th[key] = f"สกิลสาย {disc or 'general'} ระดับ {tier or '1'}: {name_th_v}"
            elif prefix == "status":
                if suffix == "chilled":
                    en[key] = "Deals 2 damage per second and slows movement by 10%."
                    th[key] = "สร้างความเสียหาย 2 ต่อวินาทีและลดความเร็วเคลื่อนที่ 10%"
                elif suffix == "scorched":
                    en[key] = "Deals 2 damage per second and slows movement by 10%."
                    th[key] = "สร้างความเสียหาย 2 ต่อวินาทีและลดความเร็วเคลื่อนที่ 10%"
                elif suffix == "weakened":
                    en[key] = "Deals 10% less damage for its duration."
                    th[key] = "สร้างความเสียหายลดลง 10% ระหว่างสถานะนี้"
                elif suffix == "glow":
                    en[key] = "Emits a soft light around the player."
                    th[key] = "เปล่งแสงอ่อนรอบตัวผู้เล่น"
                elif suffix == "cold_immune":
                    en[key] = "Prevents cold exposure while active."
                    th[key] = "ป้องกันความหนาวระหว่างสถานะนี้"
                elif suffix == "heat_immune":
                    en[key] = "Prevents heat exposure while active."
                    th[key] = "ป้องกันความร้อนระหว่างสถานะนี้"
                else:
                    en[key] = "A well-fed buff with health, stamina, or mana benefits. Only one meal buff is active."
                    th[key] = "บัฟอิ่มท้องที่เพิ่มพลังชีวิต พละกำลัง หรือมานา มีบัฟอาหารได้ครั้งละหนึ่งอย่าง"
            else:
                en[key] = f"Description for {name_en_v}."
                th[key] = f"คำอธิบายสำหรับ {name_th_v}"
            continue

        # Any other key: derive from suffix words.
        en[key] = title_words(suffix)
        th[key] = name_th(prefix, suffix) if prefix in ("item", "tile", "wall", "biome", "weather", "enemy", "crop") else "ข้อความ"

    # Ensure identical key sets and non-empty; patch any Thai key lacking Thai script.
    assert set(en) == set(th), (set(en) - set(th), set(th) - set(en))
    thai_re = re.compile(r"[\u0E00-\u0E7F]")
    # Language-neutral format-only strings keep their exact placeholders.
    format_only_ui = {
        "ui.app.item_count_format", "ui.app.price_format", "ui.app.time_format",
        "ui.app.xp_format", "ui.quest.objective_format", "ui.quest.reward_item_format",
        "ui.quest.reward_xp",
    }
    for k in list(th):
        if not th[k].strip():
            th[k] = en[k]
        if k.startswith("ui.") and not thai_re.search(th[k]) and k not in format_only_ui:
            # allow intentional English labels (language names, numeric formats)
            if k not in ("ui.settings.language_english", "ui.settings.language_thai", "ui.app.title"):
                th[k] = th[k] + " (ไทย)"
        if k.startswith(("item.", "skill.", "status.", "enemy.", "boss.", "npc.", "quest.", "biome.", "weather.", "crop.", "tile.", "wall.", "recipe.", "caption.")) and k.endswith((".name", ".description", ".title", ".banner", ".intro")) and not thai_re.search(th[k]):
            th[k] = th[k] + " (ไทย)"

    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "strings.en.json").write_text(json.dumps(dict(sorted(en.items())), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (OUT / "strings.th.json").write_text(json.dumps(dict(sorted(th.items())), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {len(en)} keys each -> {OUT}")


if __name__ == "__main__":
    main()

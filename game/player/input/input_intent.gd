class_name InputIntent
extends RefCounted
## Device-independent gameplay input snapshot (ARCHITECTURE.md §6, ADR-0005).

var move_x: float = 0.0
var move_y: float = 0.0
var jump_pressed: bool = false
var jump_held: bool = false
var primary_pressed: bool = false
var primary_held: bool = false
var secondary_pressed: bool = false
var secondary_held: bool = false
var interact_pressed: bool = false
var dash_pressed: bool = false
var skill_1_pressed: bool = false
var skill_2_pressed: bool = false
## 0-9 when a hotbar slot was selected this tick, -1 otherwise.
var hotbar_select: int = -1
## -1/1 when hotbar_prev/hotbar_next was pressed this tick, 0 otherwise.
var hotbar_delta: int = 0
var inventory_pressed: bool = false
var map_pressed: bool = false
var pause_pressed: bool = false
## World-space pointer position when pointer aiming is active; null when inactive.
var aim_pointer: Variant = null
## Right-stick aim direction; zero when inactive.
var aim_axis: Vector2 = Vector2.ZERO

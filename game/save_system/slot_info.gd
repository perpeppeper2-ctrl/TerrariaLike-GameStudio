class_name SlotInfo
extends RefCounted

var slot: int = 0
var exists: bool = false
var main_valid: bool = false
var mode: String = ""
var world_seed: String = ""
var world_size: String = ""
var updated_at_unix: int = 0
var play_time_sec: float = 0.0
var recovery_candidates: Array[int] = []

extends RefCounted


func test_hash_and_seed_fixtures(t) -> void:
	t.eq(StableHash.sha256_text_hex("phase3"), "4f3b6b822f6a8e873e6c2cf222ac3e99bf99b6a29d0d468949661796602ab8f0")
	t.eq(StableHash.derive_seed("phase1-alpha", "terrain", 1), 1949858308)
	t.eq(StableHash.derive_seed("phase1-alpha", "caves", 1), 2045015385)
	t.eq(StableHash.derive_seed("phase1-alpha", "terrain", 2), 2142260283)
	t.eq(StableHash.mix(12345, 6, 7, 8), 134683782)
	t.almost(StableHash.unit(12345, 6, 7, 8), 0.062717023, 0.000000002, "unit fixture")
	t.almost(StableHash.value_noise_1d(12345, 13, 7), 0.937600705, 0.000000002, "1d noise fixture")
	t.almost(StableHash.value_noise_2d(12345, 13, -5, 8), 0.646993108, 0.000000002, "2d noise fixture")


func test_streams_are_independent_and_deterministic(t) -> void:
	var terrain := StableHash.derive_seed("phase1-alpha", "terrain", 1)
	var caves := StableHash.derive_seed("phase1-alpha", "caves", 1)
	var liquids := StableHash.derive_seed("phase1-alpha", "liquids", 1)
	t.ne(terrain, caves, "stream names must derive distinct seeds")
	t.ne(caves, liquids, "stream names must derive distinct seeds")
	t.ne(StableHash.derive_seed("phase1-bravo", "terrain", 1), terrain, "world seeds differ")
	t.eq(StableHash.derive_seed("phase1-alpha", "terrain", 1), terrain, "repeatable")
	t.eq(StableHash.sha256_bytes(PackedByteArray()).size(), 32)
	t.eq(StableHash.sha256_hex(PackedByteArray()), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")


func test_value_noise_bounds_and_continuity(t) -> void:
	var seed_value := StableHash.derive_seed("phase1-charlie", "terrain", 1)
	var previous := StableHash.value_noise_1d(seed_value, 0, 17)
	for x in range(1, 130):
		var value := StableHash.value_noise_1d(seed_value, x, 17)
		t.check(value >= 0.0 and value <= 1.0, "1d noise in unit range")
		t.check(absf(value - previous) <= 0.25, "1d noise continuous over one tile")
		previous = value
	for y in range(-10, 11, 5):
		for x in range(-10, 11, 5):
			var value := StableHash.value_noise_2d(seed_value, x + 4000, y + 9000, 24)
			t.check(value >= 0.0 and value <= 1.0, "2d noise in unit range")
	t.eq(StableHash.value_noise_2d(seed_value, 3, 4, 0), StableHash.value_noise_2d(seed_value, 3, 4, 1), "cell size floor")

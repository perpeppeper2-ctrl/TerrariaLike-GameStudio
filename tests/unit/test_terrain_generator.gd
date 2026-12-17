extends RefCounted


func test_dimensions_and_chunk_counts(t) -> void:
	t.eq(TerrainGenerator.world_dimensions("standard"), Vector2i(2048, 512))
	t.eq(TerrainGenerator.world_dimensions("large"), Vector2i(4096, 768))
	t.eq(TerrainGenerator.world_dimensions(""), Vector2i.ZERO)
	t.eq(TerrainGenerator.world_dimensions("tiny"), Vector2i.ZERO)

	t.eq(TerrainGenerator.chunk_counts("standard"), Vector2i(64, 16))
	t.eq(TerrainGenerator.chunk_counts("large"), Vector2i(128, 24))
	t.eq(TerrainGenerator.chunk_counts("invalid"), Vector2i.ZERO)

	t.eq(TerrainGenerator.region_count(2048), 8)
	t.eq(TerrainGenerator.region_count(4096), 16)
	t.eq(TerrainGenerator.surface_base_y(512), 113)
	t.eq(TerrainGenerator.surface_base_y(768), 169)


func test_determinism_and_variation(t) -> void:
	for size_key: String in ["standard", "large"]:
		var counts := TerrainGenerator.chunk_counts(size_key)
		var sample_coords: Array[Vector2i] = [
			Vector2i(0, 3),
			Vector2i(counts.x / 2, 4),
			Vector2i(counts.x - 1, counts.y - 1),
		]
		for coord: Vector2i in sample_coords:
			var first := TerrainGenerator.generate_chunk("phase1-alpha", size_key, 1, coord)
			var second := TerrainGenerator.generate_chunk("phase1-alpha", size_key, 1, coord)
			t.check(
				first.equals_content(second),
				"%s chunk %s must be deterministic across calls" % [size_key, str(coord)]
			)
			t.eq(first.generator_version, 1)

	# Different seeds and different generator versions must produce distinct worlds.
	var alpha := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(20, 4))
	var bravo := TerrainGenerator.generate_chunk("phase1-bravo", "standard", 1, Vector2i(20, 4))
	var v2 := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 2, Vector2i(20, 4))
	t.check(not alpha.equals_content(bravo), "different seeds produce distinct terrain")
	t.check(not alpha.equals_content(v2), "different generator_version produces distinct terrain")
	t.eq(v2.generator_version, 2)

	# Out-of-bounds chunk coords or invalid size return clean empty chunks.
	var oob := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(64, 0))
	t.eq(oob.tile_x, 64)
	t.eq(oob.get_tile(0, 0), ChunkData.AIR)
	var neg := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(-1, 3))
	t.eq(neg.get_tile(0, 0), ChunkData.AIR)
	var bad_size := TerrainGenerator.generate_chunk("phase1-alpha", "invalid", 1, Vector2i(0, 0))
	t.eq(bad_size.get_tile(0, 0), ChunkData.AIR)
	t.eq(TerrainGenerator.biome_regions("phase1-alpha", "invalid", 1).size(), 0)
	t.eq(TerrainGenerator.biome_at("phase1-alpha", "invalid", 1, 10), &"")
	t.eq(TerrainGenerator.surface_y("phase1-alpha", "invalid", 1, 10), 0)


func test_fixture_seeds_biomes_and_regions(t) -> void:
	var seeds := ["phase1-alpha", "phase1-bravo", "phase1-charlie"]
	var sizes := ["standard", "large"]
	for seed_str: String in seeds:
		for size_key: String in sizes:
			var dims := TerrainGenerator.world_dimensions(size_key)
			var regions := TerrainGenerator.biome_regions(seed_str, size_key, 1)
			var expected_count := 8 if size_key == "standard" else 16
			t.eq(regions.size(), expected_count, "%s/%s region count" % [seed_str, size_key])

			var seen_biomes: Dictionary = {}
			var prev_end := 0
			for i in regions.size():
				var r: Dictionary = regions[i]
				var start := int(r["start"])
				var end := int(r["end"])
				var width := int(r["width"])
				var biome: StringName = r["biome"]
				t.eq(start, prev_end, "regions contiguous")
				t.check(end > start, "region non-empty")
				t.eq(width, end - start, "region width consistent")
				t.check(width >= 128, "%s/%s region %d width %d >= 128" % [seed_str, size_key, i, width])
				t.check(biome in TerrainGenerator.SURFACE_BIOMES, "valid surface biome %s" % biome)
				seen_biomes[biome] = true
				# biome_at matches region edges
				t.eq(TerrainGenerator.biome_at(seed_str, size_key, 1, start), biome)
				t.eq(TerrainGenerator.biome_at(seed_str, size_key, 1, end - 1), biome)
				prev_end = end

			t.eq(prev_end, dims.x, "regions span full world width")
			for expected_biome: StringName in TerrainGenerator.SURFACE_BIOMES:
				t.check(
					seen_biomes.has(expected_biome),
					"%s/%s must include biome %s" % [seed_str, size_key, expected_biome]
				)


func test_depth_band_transitions(t) -> void:
	var dims := TerrainGenerator.world_dimensions("standard")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "invalid", 1, Vector2i(10, 10)), "outside")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(-1, 10)), "outside")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(10, -1)), "outside")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(dims.x, 10)), "outside")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(10, dims.y)), "outside")

	var x := 512
	var sy := TerrainGenerator.surface_y("phase1-alpha", "standard", 1, x)
	t.check(sy >= 24 and sy <= dims.y - 80, "surface_y within sky/bottom clamp")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, 0)), "sky")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, sy - 1)), "sky")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, sy)), "surface")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, sy + 23)), "surface")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, sy + 24)), "shallow")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, sy + 99)), "shallow")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, sy + 100)), "deep")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, sy + 189)), "deep")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, sy + 190)), "hollow")
	t.eq(TerrainGenerator.depth_band("phase1-alpha", "standard", 1, Vector2i(x, dims.y - 1)), "hollow")


func test_unbreakable_boundaries_and_strata(t) -> void:
	for size_key: String in ["standard", "large"]:
		var dims := TerrainGenerator.world_dimensions(size_key)
		var counts := TerrainGenerator.chunk_counts(size_key)

		# Left boundary: columns 0..7 are tile.worldwall at all depths.
		for cy in [0, 4, counts.y - 1]:
			var left_chunk := TerrainGenerator.generate_chunk("phase1-alpha", size_key, 1, Vector2i(0, cy))
			for ly in ChunkData.CHUNK_SIZE:
				for lx in TerrainGenerator.BORDER_COLUMNS:
					t.eq(left_chunk.get_tile(lx, ly), TerrainGenerator.TILE_WORLDWALL, "left border worldwall")

		# Right boundary: columns (width-8)..(width-1) are tile.worldwall.
		var right_chunk := TerrainGenerator.generate_chunk("phase1-alpha", size_key, 1, Vector2i(counts.x - 1, 5))
		for ly in ChunkData.CHUNK_SIZE:
			for lx in range(ChunkData.CHUNK_SIZE - TerrainGenerator.BORDER_COLUMNS, ChunkData.CHUNK_SIZE):
				t.eq(right_chunk.get_tile(lx, ly), TerrainGenerator.TILE_WORLDWALL, "right border worldwall")

		# Bottom boundary: bottom 12 rows (inside left/right walls) are tile.worldstone.
		var bottom_chunk := TerrainGenerator.generate_chunk("phase1-alpha", size_key, 1, Vector2i(10, counts.y - 1))
		var start_ly := ChunkData.CHUNK_SIZE - TerrainGenerator.BORDER_BOTTOM_ROWS
		for ly in range(start_ly, ChunkData.CHUNK_SIZE):
			for lx in ChunkData.CHUNK_SIZE:
				t.eq(bottom_chunk.get_tile(lx, ly), TerrainGenerator.TILE_WORLDSTONE, "bottom border worldstone")

		# Sky above surface is air with no liquids.
		var sky_chunk := TerrainGenerator.generate_chunk("phase1-alpha", size_key, 1, Vector2i(10, 0))
		for ly in ChunkData.CHUNK_SIZE:
			for lx in ChunkData.CHUNK_SIZE:
				t.eq(sky_chunk.get_tile(lx, ly), ChunkData.AIR, "sky air")
				t.eq(sky_chunk.get_liquid(lx, ly), ChunkData.NO_LIQUID, "no liquid in sky")
				t.eq(sky_chunk.get_liquid_level(lx, ly), 0, "no liquid level in sky")

		# Verify surface tiles match biome (sampling outside stamped structure footprints).
		var regions := TerrainGenerator.biome_regions("phase1-alpha", size_key, 1)
		var plan := WorldStructures.plan_world("phase1-alpha", size_key, 1)
		var feature_rects: Array[Rect2i] = []
		for f: Dictionary in plan["features"]:
			feature_rects.append((f["rect"] as Rect2i).grow(3))
		for r: Dictionary in regions:
			var r_start := int(r["start"])
			var r_end := int(r["end"])
			var mid_x := clampi((r_start + r_end) / 2, 16, dims.x - 17)
			var sample_x := -1
			for off in range(0, 128):
				for cand: int in [mid_x + off, mid_x - off]:
					if cand < r_start + 8 or cand >= r_end - 8:
						continue
					var cand_sy := TerrainGenerator.surface_y("phase1-alpha", size_key, 1, cand)
					var covered := false
					for fr: Rect2i in feature_rects:
						if fr.has_point(Vector2i(cand, cand_sy)):
							covered = true
							break
					if not covered:
						sample_x = cand
						break
				if sample_x >= 0:
					break
			t.check(sample_x >= 0, "found unstructured surface sample for %s" % str(r["biome"]))
			if sample_x < 0:
				continue
			var sy := TerrainGenerator.surface_y("phase1-alpha", size_key, 1, sample_x)
			var cx := sample_x / ChunkData.CHUNK_SIZE
			var cy := sy / ChunkData.CHUNK_SIZE
			var chunk := TerrainGenerator.generate_chunk("phase1-alpha", size_key, 1, Vector2i(cx, cy))
			var lx := sample_x % ChunkData.CHUNK_SIZE
			var ly := sy % ChunkData.CHUNK_SIZE
			var expected_surface := TerrainGenerator._surface_tile(r["biome"])
			t.eq(chunk.get_tile(lx, ly), expected_surface, "surface tile matches biome")
			if ly > 0:
				t.eq(chunk.get_tile(lx, ly - 1), ChunkData.AIR, "tile above surface is air")


func test_caves_and_bounded_liquid_pockets(t) -> void:
	var seeds := ["phase1-alpha", "phase1-bravo", "phase1-charlie"]
	for seed_str: String in seeds:
		var cave_air_count := 0
		var water_count := 0
		var lava_count := 0
		var gloam_count := 0
		var counts := TerrainGenerator.chunk_counts("standard")
		var regions := TerrainGenerator.biome_regions(seed_str, "standard", 1)

		# Sample shallow, deep, and hollow chunks across every biome region.
		for r: Dictionary in regions:
			var mid_x := clampi((int(r["start"]) + int(r["end"])) / 2, 16, 2048 - 17)
			var cx := mid_x / ChunkData.CHUNK_SIZE
			for cy in range(5, counts.y - 1):
				var chunk := TerrainGenerator.generate_chunk(seed_str, "standard", 1, Vector2i(cx, cy))
				for ly in ChunkData.CHUNK_SIZE:
					var wy := cy * ChunkData.CHUNK_SIZE + ly
					for lx in ChunkData.CHUNK_SIZE:
						var wx := cx * ChunkData.CHUNK_SIZE + lx
						var sy := TerrainGenerator.surface_y(seed_str, "standard", 1, wx)
						var depth := wy - sy
						var tile := chunk.get_tile(lx, ly)
						var liq := chunk.get_liquid(lx, ly)
						var lvl := chunk.get_liquid_level(lx, ly)
						if depth > 12 and tile == ChunkData.AIR:
							cave_air_count += 1
						if tile == TerrainGenerator.TILE_GLOAM_ROCK:
							gloam_count += 1
						if liq == ChunkData.LIQUID_WATER:
							water_count += 1
							t.check(tile == ChunkData.AIR, "water only in air cells")
							t.check(depth > 30, "water only below depth 30")
							t.eq(lvl, ChunkData.MAX_LIQUID_LEVEL, "water level bounded 1..8")
						elif liq == ChunkData.LIQUID_LAVA:
							lava_count += 1
							t.check(tile == ChunkData.AIR, "lava only in air cells")
							t.check(depth > 30, "lava only below depth 30")
							t.eq(lvl, ChunkData.MAX_LIQUID_LEVEL, "lava level bounded 1..8")
						else:
							t.eq(liq, ChunkData.NO_LIQUID)
							t.eq(lvl, 0)

		t.check(cave_air_count > 0, "%s generates underground caves" % seed_str)
		t.check(gloam_count > 0, "%s generates hollow deep gloam_rock" % seed_str)
		t.check(water_count > 0, "%s generates bounded water pockets" % seed_str)
		t.check(lava_count > 0, "%s generates bounded lava pockets" % seed_str)

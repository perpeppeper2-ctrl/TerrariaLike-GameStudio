extends RefCounted

const DT := 1.0 / 60.0
const FLOOR_Y := 320.0  # floor row 20 * 16 px

var _cfg: MovementConfig


func _config() -> MovementConfig:
	if _cfg == null:
		_cfg = load("res://data/movement/movement_config.tres")
	return _cfg


func _world(floor_row: int = 20, width_tiles: int = 48) -> WorldState:
	var solids := {&"air": false, &"tile.stone": true, &"tile.grass": true}
	var world := WorldState.new(solids, Vector2i(width_tiles, 27))
	for cy in ceili(27.0 / ChunkData.CHUNK_SIZE):
		for cx in ceili(float(width_tiles) / ChunkData.CHUNK_SIZE):
			world.create_chunk(Vector2i(cx, cy))
	for x in width_tiles:
		for y in range(floor_row, 27):
			world.set_tile(Vector2i(x, y), &"tile.stone")
	return world


func _ledge_world() -> WorldState:
	var solids := {&"air": false, &"tile.stone": true}
	var world := WorldState.new(solids, Vector2i(48, 27))
	world.create_chunk(Vector2i(0, 0))
	world.create_chunk(Vector2i(1, 0))
	for x in 10:
		for y in range(20, 27):
			world.set_tile(Vector2i(x, y), &"tile.stone")
	return world


func _intent(move_x: float = 0.0, jump_pressed: bool = false, jump_held: bool = false) -> InputIntent:
	var intent := InputIntent.new()
	intent.move_x = move_x
	intent.jump_pressed = jump_pressed
	intent.jump_held = jump_held
	return intent


func _settle(motor: PlayerMotor, world: WorldState) -> void:
	for _i in 4:
		motor.step(DT, _intent(), world)


func test_config_valid(t) -> void:
	var cfg := _config()
	t.check(cfg != null, "movement config loads")
	t.eq(cfg.validate(), "")
	t.check(cfg.move_speed > 0.0 and cfg.jump_velocity > 0.0 and cfg.gravity > 0.0, "positive tuning")


func test_falls_and_lands_on_floor(t) -> void:
	var world := _world()
	var motor := PlayerMotor.new(_config(), Vector2(100.0, 100.0))
	for _i in 120:
		motor.step(DT, _intent(), world)
	t.eq(motor.on_floor, true)
	t.almost(motor.position.y, FLOOR_Y, 0.001, "feet rest on floor top")
	t.almost(motor.position.x, 100.0, 0.001, "no horizontal drift")
	t.eq(motor.velocity.y, 0.0)
	t.eq(world.rect_collides(motor.body_rect()), false)


func test_walks_at_configured_speed_and_stops(t) -> void:
	var world := _world()
	var motor := PlayerMotor.new(_config(), Vector2(100.0, FLOOR_Y))
	_settle(motor, world)
	var max_speed := 0.0
	for _i in 60:
		motor.step(DT, _intent(1.0), world)
		max_speed = maxf(max_speed, motor.velocity.x)
	t.almost(motor.velocity.x, _config().move_speed, 0.001, "reaches move_speed")
	t.check(max_speed <= _config().move_speed + 0.001, "never exceeds move_speed")
	t.check(motor.position.x > 100.0, "moved right")
	for _i in 60:
		motor.step(DT, _intent(), world)
	t.almost(motor.velocity.x, 0.0, 0.001, "friction stops movement")
	t.eq(motor.on_floor, true)


func test_wall_blocks_horizontal_movement(t) -> void:
	var world := _world()
	for y in range(17, 20):
		world.set_tile(Vector2i(20, y), &"tile.stone")
	var motor := PlayerMotor.new(_config(), Vector2(100.0, FLOOR_Y))
	_settle(motor, world)
	for _i in 180:
		motor.step(DT, _intent(1.0), world)
		t.check(motor.body_rect().end.x <= 320.001, "body does not penetrate wall")
	t.almost(motor.position.x, 314.0, 0.001, "stands against wall (320 - half width)")
	t.eq(motor.velocity.x, 0.0)
	t.eq(motor.on_floor, true)
	# Left wall collision as well.
	var left_world := _world()
	for y in range(17, 20):
		left_world.set_tile(Vector2i(10, y), &"tile.stone")
	var left_motor := PlayerMotor.new(_config(), Vector2(250.0, FLOOR_Y))
	_settle(left_motor, left_world)
	for _i in 180:
		left_motor.step(DT, _intent(-1.0), left_world)
	# Wall occupies x 160..176; approaching from the right, the body's left edge stops at 176.
	t.almost(left_motor.position.x, 182.0, 0.001, "stands right of wall (176 + half width)")
	t.eq(left_motor.velocity.x, 0.0)


func test_axis_separated_collision_slides_along_wall(t) -> void:
	var world := _world()
	for y in range(14, 20):
		world.set_tile(Vector2i(20, y), &"tile.stone")
	var motor := PlayerMotor.new(_config(), Vector2(314.0, FLOOR_Y))
	_settle(motor, world)
	var max_x := motor.position.x
	for _i in 120:
		motor.step(DT, _intent(1.0), world)
		max_x = maxf(max_x, motor.position.x)
	t.almost(max_x, 314.0, 0.001, "x blocked by wall")
	t.almost(motor.position.x, 314.0, 0.001, "stays beside wall")
	t.almost(motor.position.y, FLOOR_Y, 0.001, "stays on floor while pushing")
	t.eq(motor.on_floor, true)
	# Falling while pushing into a wall still lands on the floor (y axis independent).
	# Starts already alongside the wall (wall spans rows 14..19) so it cannot drift over it.
	var fall_motor := PlayerMotor.new(_config(), Vector2(314.0, 240.0))
	for _i in 120:
		fall_motor.step(DT, _intent(1.0), world)
	t.almost(fall_motor.position.y, FLOOR_Y, 0.001, "still falls and lands (y axis independent)")
	t.almost(fall_motor.position.x, 314.0, 0.001, "pushed out of wall while falling")
	t.eq(fall_motor.on_floor, true)


func test_jump_apex_and_landing(t) -> void:
	var world := _world()
	var motor := PlayerMotor.new(_config(), Vector2(100.0, FLOOR_Y))
	_settle(motor, world)
	var min_y := motor.position.y
	var left_floor := false
	for n in 100:
		motor.step(DT, _intent(0.0, n == 0, true), world)
		min_y = minf(min_y, motor.position.y)
		if not motor.on_floor:
			left_floor = true
	var height := FLOOR_Y - min_y
	t.eq(left_floor, true)
	t.check(height > 42.0 and height < 56.0, "full jump apex near 3 tiles (got %.2f px)" % height)
	t.eq(motor.on_floor, true, "landed after jump")
	t.almost(motor.position.y, FLOOR_Y, 0.001)
	t.eq(motor.velocity.y, 0.0)


func test_variable_jump_height(t) -> void:
	var world := _world()
	var full_motor := PlayerMotor.new(_config(), Vector2(100.0, FLOOR_Y))
	_settle(full_motor, world)
	var full_min := full_motor.position.y
	for n in 100:
		full_motor.step(DT, _intent(0.0, n == 0, true), world)
		full_min = minf(full_min, full_motor.position.y)
	var short_motor := PlayerMotor.new(_config(), Vector2(100.0, FLOOR_Y))
	_settle(short_motor, world)
	var short_min := short_motor.position.y
	for n in 100:
		short_motor.step(DT, _intent(0.0, n == 0, n < 2), world)
		short_min = minf(short_min, short_motor.position.y)
	var full_height := FLOOR_Y - full_min
	var short_height := FLOOR_Y - short_min
	t.check(short_height > 5.0 and short_height < 30.0, "short hop is low (got %.2f px)" % short_height)
	t.check(full_height - short_height > 10.0, "releasing jump cuts height")
	t.eq(short_motor.on_floor, true, "short hop lands")


func test_coyote_time_window(t) -> void:
	var world := _ledge_world()
	var motor := PlayerMotor.new(_config(), Vector2(150.0, FLOOR_Y))
	_settle(motor, world)
	var left_ledge := false
	for _i in 90:
		motor.step(DT, _intent(1.0), world)
		if not motor.on_floor:
			left_ledge = true
			break
	t.eq(left_ledge, true, "walked off the ledge")
	motor.step(DT, _intent(1.0, true, true), world)
	t.check(motor.velocity.y < -100.0, "jumped within coyote window (vy=%f)" % motor.velocity.y)
	# After the window expires, jump input must not jump.
	var world2 := _ledge_world()
	var motor2 := PlayerMotor.new(_config(), Vector2(150.0, FLOOR_Y))
	_settle(motor2, world2)
	for _i in 90:
		motor2.step(DT, _intent(1.0), world2)
		if not motor2.on_floor:
			break
	for _i in 8:
		motor2.step(DT, _intent(1.0), world2)
	t.eq(motor2.on_floor, false)
	motor2.step(DT, _intent(1.0, true, true), world2)
	t.check(motor2.velocity.y > -10.0, "no jump after coyote window (vy=%f)" % motor2.velocity.y)


func test_jump_buffer_on_landing(t) -> void:
	var world := _world()
	var motor := PlayerMotor.new(_config(), Vector2(100.0, 100.0))
	var pressed := false
	var pressed_airborne := false
	var landed_after_press := false
	var buffered_jump := false
	for _i in 120:
		var press := false
		if not pressed and motor.position.y > FLOOR_Y - 30.0:
			press = true
			pressed = true
			pressed_airborne = not motor.on_floor
		motor.step(DT, _intent(0.0, press, pressed), world)
		if pressed:
			if motor.on_floor:
				landed_after_press = true
			if landed_after_press and motor.velocity.y < -100.0:
				buffered_jump = true
				break
	t.check(pressed and pressed_airborne, "pressed jump while airborne")
	t.check(landed_after_press, "landed after press")
	t.check(buffered_jump, "buffered jump fired on landing")

class_name ShadeGrid
extends Node3D

## ShadeGrid — gameplay truth for "where can Dracula walk?".
##
## The grid lies on the ground in this node's local XZ plane: x from 0 to size.x,
## z from 0 to -size.y (levels run toward −Z). Each cell is:
##   * SOLID   if a box (foot to head height) at the cell overlaps solid_mask bodies
##             (walls, buildings, the wagon, statues…), computed once at setup.
##   * SHADED  if a ray from the cell's ground point toward the sun hits the
##             shadow_caster layer — the exact test ShadowSensor uses, so the
##             rendered shadows, Dracula's exposure meter and walkable cells agree.
##   * WALKABLE = shaded and not solid.
##
## Performance (mobile): at setup every cell is ray-tested at `mask_samples` sun
## azimuths × `mask_elevation_samples` elevations across the level's ranges. Cells that never change are frozen as
## always-lit / always-shaded; only the "variable" cells (dilated by one cell for
## safety) are re-cast when the sun moves. Re-casts are time-sliced (`rays_per_frame`)
## and throttled to `max_updates_per_second` while the sun moves; refresh_soon() starts
## an immediate pass with a bigger budget (`settle_rays_per_frame`) when the sun settles,
## so the exact walkable area is ready within a few frames without a long frame spike.
## refresh_now() is the synchronous version (setup and tools).
##
## Moving casters (villagers, layer 6 "moving_caster"): their shade counts too. Live shade
## passes include them; the variable mask and the solver tools ignore them (static_mask()).
## Because they move while the sun stands still, up to max_updates_per_second the cells in a
## mover's shadow strip (this pass's and last pass's) are re-cast with the full mask whenever he
## moved or the sun turned. One mover per physics tick, in turn: four at once took 3.4 ms on a PC.
##
## Pathfinding: A* over walkable cells with 8-way moves (no corner cutting) plus
## optional hops: a straight jump of up to max_hop_distance across non-solid, lit
## cells to another walkable cell.

## Emitted after a complete shade pass (all variable cells re-cast).
signal shade_updated

## A villager and what the last pass over his shadow saw.
class Mover:
	var node: Node3D
	var key := PackedFloat32Array()    # sun direction, his x / z, lying
	var cells := PackedInt32Array()    # cells re-cast
	var left := PackedInt32Array()     # and by the pass before: a body's move reaches the rays a physics step late (Jolt), so cells he left are cast twice
	var settle := false                # one more pass after he stops (bodies sync a step late)

const CASTER_LAYER_BIT: int = 1 << 3   # project layer 4 "shadow_caster"
const MOVER_LAYER_BIT: int = 1 << 5    # project layer 6 "moving_caster" (villagers)

@export_group("Grid")
## Ground area covered by the grid, meters (x = width, y = depth along −Z).
@export var size: Vector2 = Vector2(12.0, 50.0)
## Cell edge length, meters (0.25–0.4 recommended).
@export_range(0.2, 1.0) var cell_size: float = 0.4
## Height above the ground of each cell's shade sample point (keep equal to
## Dracula's foot sample markers).
@export var sample_height: float = 0.15

@export_group("Physics")
@export var ray_length: float = 60.0
@export_flags_3d_physics var caster_mask: int = CASTER_LAYER_BIT | MOVER_LAYER_BIT
## Layers that make a cell solid (obstacles + shadow casters standing on the ground).
@export_flags_3d_physics var solid_mask: int = (1 << 2) | (1 << 3)
## Solid probe: vertical span (from, to) above the ground, and footprint inset.
@export var solid_probe_heights: Vector2 = Vector2(0.15, 1.9)
@export var solid_probe_inset: float = 0.04

@export_group("Movement")
## Longest sunlit gap Dracula may hop across, meters (0 = hops disabled).
@export var max_hop_distance: float = 1.0
## Extra path cost per hop (prefer walking when possible).
@export var hop_penalty: float = 2.0
## Corridor radius for line-of-sight path smoothing (m). Matches Dracula's footprint.
@export var path_smoothing_radius: float = 0.15

## He may go wherever there is no wall, lit or not (open_ground, the sunrise run). No shade rays at all.
@export var ignore_sun: bool = false

@export_group("Performance")
## Sun azimuth × elevation samples used at setup to find cells that can change shade.
@export var mask_samples: int = 7
@export var mask_elevation_samples: int = 3
## Ray budget per physics frame for incremental re-casts (batch size during drag).
@export var rays_per_frame: int = 150
## Ray budget per frame for the pass that runs when the sun settles or releases.
@export var settle_rays_per_frame: int = 600
## Throttle for incremental passes while the sun is moving.
@export var max_updates_per_second: float = 10.0
## Ray time allowed per physics tick for the sun pass (ms).
@export var tick_budget_ms: float = 2.5
## Ray time allowed per rendered frame (ms), across all its physics ticks and the villager
## re-casts: a slow frame runs 2-4 ticks, and the per-tick cap alone let those add up to
## 6-17 ms on phones. Lower = smaller spikes but the walkable shade trails a turning sun
## longer on slow devices (tune on the phone; a full pass is ~30 ms of rays on a desktop).
@export var frame_budget_ms: float = 4.0

@export_group("Moving casters")
## Count moving casters' shade (villagers). Off = they cast only a visual shadow.
@export var moving_shade: bool = true
## Caster height used to size each mover's shadow strip (m) and the longest strip (m).
@export var mover_height: float = 1.9
@export var mover_reach: float = 8.0
## Half width of the strip re-cast around a mover's shadow (m).
@export var mover_half_width: float = 0.6

## The same ground with nothing but its walls: there the move stick walks him, in the shade and in the sun. (The sunrise run's grid is
## that already.)
var open_ground: ShadeGrid
var cols: int = 0
var rows: int = 0
## Goes up by one each time a shade pass completes (just before shade_updated), so callers
## can tell whether something they computed from the shade is still current.
var shade_version: int = 0
var _near_labels := PackedInt32Array()
var _near_key := Vector4i(-1, -1, -1, -1)

var _solid: PackedByteArray = PackedByteArray()
var _ground := AStarGrid2D.new()   # the same walls, for find_ground_path()
## Sun gates of the level (set by LevelSolver): compute_walkable_fast() shuts the ones whose crystal is in shade.
var sun_gates: Array = []
var _shaded: PackedByteArray = PackedByteArray()
var _open: PackedByteArray = PackedByteArray()         # 1 = walkable: shaded and not solid (_set_shade keeps it)
var _variable: PackedInt32Array = PackedInt32Array()   # cell indices that can change shade
var _sun: SunRig
var _query: PhysicsRayQueryParameters3D
var _dirty: bool = false
var _sweep_pos: int = -1          # -1 = idle
var _sweep_dir: Vector3
var _last_sweep_start: float = -100.0
var _clock: float = 0.0
var _hop_cells: int = 0
var _budget: int = 300
var _frame: int = -1              # Engine.get_process_frames() of the ray time below
var _frame_used_usec: int = 0
var _walk_labels: PackedInt32Array = PackedInt32Array()   # walking-only regions, cached per shade pass
var _movers: Array[Mover] = []
var _mover_turn: int = 0          # whose shadow is re-cast next
var _mover_clock: float = 0.0
var _mover_flipped: bool = false  # a guard's shadow changed a cell since shade_version last went up
# Tools only (LevelSolver): their own copy of the frozen shade + variable cells, so a solve
# never touches the live arrays a running level uses.
var _tool_shaded: PackedByteArray = PackedByteArray()
var _tool_variable: PackedInt32Array = PackedInt32Array()

func _ready() -> void:
	_query = PhysicsRayQueryParameters3D.new()
	_query.collide_with_areas = false
	set_physics_process(false)   # PDF §4: idle until setup()

## Builds the solid map, the variable-cell mask and the first shade pass.
## Call after the level's bodies are in the physics space (≥1 physics frame).
func setup(sun: SunRig, azimuth_min: float, azimuth_max: float, elevation_min: float, elevation_max: float) -> void:
	_sun = sun
	build_static()
	if ignore_sun:
		_shade_all()
		open_ground = self
		return
	open_ground = _without_sun()
	var masks := _build_variable_mask(azimuth_min, azimuth_max, elevation_min, elevation_max)
	_shaded = masks[0]
	_open = _shaded.duplicate()   # no solid cell is marked shaded there
	_variable = masks[1]
	refresh_now()
	set_physics_process(true)

func _without_sun() -> ShadeGrid:
	var g := ShadeGrid.new()
	g.ignore_sun = true
	g.size = size
	g.cell_size = cell_size
	g.path_smoothing_radius = path_smoothing_radius
	g.cols = cols
	g.rows = rows
	g._solid = _solid.duplicate()
	g._ground = _ground
	g._shade_all()
	add_child(g)   # in the same place
	return g

func _shade_all() -> void:
	_shaded.resize(cell_count())
	_open.resize(cell_count())
	for i in cell_count():
		_set_shade(i, 1)

## Grid dimensions + solid map only (no sun needed). Used by setup() and LevelSolver.
func build_static() -> void:
	cols = maxi(1, int(ceil(size.x / cell_size)))
	rows = maxi(1, int(ceil(size.y / cell_size)))
	_hop_cells = int(floor(max_hop_distance / cell_size)) + 1 if max_hop_distance > 0.0 else 0
	_build_solid()

# ── Queries ───────────────────────────────────────────────────────────────

func cell_count() -> int:
	return cols * rows

func index_of(c: Vector2i) -> int:
	return c.y * cols + c.x

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows

func cell_at(world: Vector3) -> Vector2i:
	var l := to_local(world)
	return Vector2i(int(floor(l.x / cell_size)), int(floor(-l.z / cell_size)))

func cell_center(c: Vector2i) -> Vector3:
	return to_global(Vector3((c.x + 0.5) * cell_size, 0.0, -(c.y + 0.5) * cell_size))

func is_solid(c: Vector2i) -> bool:
	return in_bounds(c) and _solid[index_of(c)] != 0

func is_shaded(c: Vector2i) -> bool:
	return in_bounds(c) and _shaded[index_of(c)] != 0

func is_walkable(c: Vector2i) -> bool:
	if not in_bounds(c):
		return false
	return _open[index_of(c)] != 0

## Close (true) or reopen cells at run time (SunGate).
func set_blocked(cells: PackedInt32Array, on: bool) -> void:
	for i in cells:
		_solid[i] = 1 if on else 0
		_set_shade(i, _shaded[i])
		@warning_ignore("integer_division")
		_ground.set_point_solid(Vector2i(i % cols, i / cols), on)
	_walk_labels = PackedInt32Array()
	shade_version += 1
	request_refresh()
	if open_ground and open_ground != self:
		open_ground.set_blocked(cells, on)

func is_busy() -> bool:
	return _sweep_pos >= 0 or _dirty

## Nearest walkable cell within `radius` cells (for a start position on a cell edge).
## Deep shade: `c` is walkable and every cell within `r` cells is shade or wall (no sunny edge:
## his feet, 0.12 m off centre, stay in shade).
func is_deep_shade(c: Vector2i, r: int = 1) -> bool:
	if not is_walkable(c):
		return false
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var m := c + Vector2i(dx, dy)
			if not in_bounds(m) or (not is_shaded(m) and not is_solid(m)):
				return false
	return true

## The nearest deep-shade cell (rings out to `radius` cells), or (-1, -1). Used to place Dracula at
## level start, the same rule LevelSolver uses for the start.
func nearest_deep_shade(c: Vector2i, radius: int = 10) -> Vector2i:
	for ring in radius + 1:
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var m := c + Vector2i(dx, dy)
				var d := Vector2(dx, dy).length()
				if d < best_d and is_deep_shade(m):
					best = m
					best_d = d
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

func nearest_walkable(c: Vector2i, radius: int = 2) -> Vector2i:
	if is_walkable(c):
		return c
	var best := Vector2i(-1, -1)
	var best_d := 1 << 30
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var n := c + Vector2i(dx, dy)
			var d := dx * dx + dy * dy
			if d < best_d and is_walkable(n):
				best = n
				best_d = d
	return best

# ── Shade updates ─────────────────────────────────────────────────────────

## Ask for a re-cast (throttled, time-sliced). Call whenever the sun moves.
func request_refresh() -> void:
	_dirty = not ignore_sun

## Immediate (un-throttled) pass with the settle budget; is_busy() stays true until done.
func refresh_soon() -> void:
	if ignore_sun:
		return
	_dirty = false
	_sweep_pos = 0
	_budget = settle_rays_per_frame
	_sweep_dir = _sun.get_toward_sun()

## Full synchronous re-cast of all variable cells at the sun's current angle.
func refresh_now() -> void:
	_dirty = false
	_sweep_pos = -1
	var dir := _sun.get_toward_sun()
	var space := get_world_3d().direct_space_state
	for i in _variable:
		_set_shade(i, 1 if _ray_shaded(space, i, dir, caster_mask) else 0)
	_walk_labels = PackedInt32Array()
	shade_version += 1
	shade_updated.emit()

func _physics_process(delta: float) -> void:
	_clock += delta
	_mover_clock += delta
	if Engine.get_process_frames() != _frame:
		_frame = Engine.get_process_frames()
		_frame_used_usec = 0
	# A villager's shadow is re-cast in one go (not sliced): wait a frame when this one's ray time is spent.
	var wait := 1.0 / (max_updates_per_second * maxi(1, _movers.size()))
	if not _movers.is_empty() and _mover_clock >= wait and _frame_used_usec < int(frame_budget_ms * 1000.0):
		_mover_clock = minf(_mover_clock - wait, wait)
		var tm := Time.get_ticks_usec()
		_mover_turn = (_mover_turn + 1) % _movers.size()
		_update_mover(_movers[_mover_turn])
		# No shade_updated here (its listeners are for the sun). The version goes up once a round, not once a villager:
		# every cache keyed by it is rebuilt.
		if _mover_turn == 0 and _mover_flipped:
			_mover_flipped = false
			_walk_labels = PackedInt32Array()
			shade_version += 1
		_frame_used_usec += Time.get_ticks_usec() - tm
	if _sweep_pos < 0:
		if not _dirty or _clock - _last_sweep_start < 1.0 / max_updates_per_second:
			return
		_dirty = false
		_last_sweep_start = _clock
		_sweep_pos = 0
		_budget = rays_per_frame
		_sweep_dir = _sun.get_toward_sun()
	var allowed := mini(int(tick_budget_ms * 1000.0), int(frame_budget_ms * 1000.0) - _frame_used_usec)
	if allowed <= 0:
		return   # this frame's ray time is spent (an earlier tick or the movers): go on next frame
	var t0 := Time.get_ticks_usec()
	var space := get_world_3d().direct_space_state
	var end := mini(_sweep_pos + _budget, _variable.size())
	for k in range(_sweep_pos, end):
		var i := _variable[k]
		_set_shade(i, 1 if _ray_shaded(space, i, _sweep_dir, caster_mask) else 0)
		if (k & 15) == 0 and Time.get_ticks_usec() - t0 > allowed:
			end = k + 1
			break
	_frame_used_usec += Time.get_ticks_usec() - t0
	_sweep_pos = end
	if _sweep_pos >= _variable.size():
		_sweep_pos = -1
		_walk_labels = PackedInt32Array()
		shade_version += 1
		shade_updated.emit()

## Tools (LevelSolver): build the variable-cell mask for these sun ranges without a SunRig,
## exactly as setup() does, so compute_walkable_fast() matches the in-game shade.
## Never modifies the live shade (safe to call on a running level).
func prepare_variable_mask(az_min: float, az_max: float, el_min: float, el_max: float) -> void:
	var masks := _build_variable_mask(az_min, az_max, el_min, el_max)
	_tool_shaded = masks[0]
	_tool_variable = masks[1]

## Walkable mask for a sun direction, re-casting only the variable cells (same truth the
## game uses). Call prepare_variable_mask() first.
func compute_walkable_fast(dir: Vector3) -> PackedByteArray:
	var space := get_world_3d().direct_space_state
	var out := PackedByteArray()
	out.resize(cell_count())
	for i in cell_count():
		out[i] = 1 if _solid[i] == 0 and _tool_shaded[i] != 0 else 0
	for i in _tool_variable:
		out[i] = 1 if _ray_shaded(space, i, dir) else 0
	for gate: SunGate in sun_gates:
		if not gate.lit_at(dir):
			for i in gate.cells(self):
				out[i] = 0
	return out

## Shade test for an arbitrary sun direction (used by the level validator).
func compute_walkable_for(dir: Vector3) -> PackedByteArray:
	var space := get_world_3d().direct_space_state
	var out := PackedByteArray()
	out.resize(cell_count())
	for i in cell_count():
		out[i] = 1 if _solid[i] == 0 and _ray_shaded(space, i, dir) else 0
	return out

func _set_shade(i: int, shaded: int) -> void:
	_shaded[i] = shaded
	_open[i] = shaded if _solid[i] == 0 else 0

func _ray_shaded(space: PhysicsDirectSpaceState3D, i: int, dir: Vector3, mask: int = -1) -> bool:
	@warning_ignore("integer_division")
	var c := Vector2i(i % cols, i / cols)
	var p := cell_center(c) + Vector3(0.0, sample_height, 0.0)
	return ShadowSensor.is_point_shaded(space, _query, p, dir, ray_length, static_mask() if mask < 0 else mask)

## Casters that never move (the mask for shade passes, the variable mask and the tools).
func static_mask() -> int:
	return caster_mask & ~MOVER_LAYER_BIT

# ── Moving casters ────────────────────────────────────────────────────────

## Register a node whose shade (a body on layer 6 under it) moves with it, e.g. a villager.
func add_moving_caster(n: Node3D) -> void:
	if moving_shade and n and not _movers.any(func(m: Mover) -> bool: return m.node == n):
		var m := Mover.new()
		m.node = n
		_movers.append(m)

## Re-cast the cells in a mover's shadow strip (and those it just left) when he moved or the
## sun turned; frozen cells are included, so shade cast on always-lit ground appears and
## clears too.
func _update_mover(m: Mover) -> void:
	if _sun == null or not is_instance_valid(m.node):
		return
	var dir := _sun.get_toward_sun()
	var at := m.node.global_position
	var key := PackedFloat32Array([dir.x, dir.y, dir.z, at.x, at.z, 1.0 if m.node is VillagerController and m.node.is_down else 0.0])
	var changed := m.key.is_empty()
	for k in m.key.size():
		if absf(key[k] - m.key[k]) > (0.002 if k < 3 else 0.05):
			changed = true
			break
	if not changed and not m.settle:
		return
	m.settle = changed
	m.key = key
	var cells := {}
	var flat := Vector3(-dir.x, 0.0, -dir.z)
	var horiz := flat.length()
	var length := minf(mover_reach, mover_height * horiz / maxf(dir.y, 0.05))
	flat = flat / maxf(horiz, 0.0001)
	var side := Vector3(-flat.z, 0.0, flat.x)
	var steps := int(ceil(length / cell_size)) + 1
	var wide := int(ceil(mover_half_width / cell_size))
	for a in steps + 1:
		for b in range(-wide, wide + 1):
			var c := cell_at(at + flat * (a * cell_size) + side * (b * cell_size))
			if in_bounds(c):
				cells[index_of(c)] = true
	var space := get_world_3d().direct_space_state
	var now := PackedInt32Array(cells.keys())
	for i in m.cells:
		cells[i] = true
	for i in m.left:
		cells[i] = true
	for i: int in cells:
		if _solid[i] == 0:
			var v := 1 if _ray_shaded(space, i, dir, caster_mask) else 0
			if v != _shaded[i]:
				_set_shade(i, v)
				_mover_flipped = true
	m.left = m.cells
	m.cells = now

func _build_solid() -> void:
	_solid.resize(cell_count())
	_shaded.resize(cell_count())
	_open.resize(cell_count())
	var space := get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	var span := solid_probe_heights.y - solid_probe_heights.x
	box.size = Vector3(cell_size - 2.0 * solid_probe_inset, span, cell_size - 2.0 * solid_probe_inset)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = solid_mask
	_ground.region = Rect2i(0, 0, cols, rows)
	_ground.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_ground.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_ground.update()
	for i in cell_count():
		@warning_ignore("integer_division")
		var c := Vector2i(i % cols, i / cols)
		q.transform = Transform3D(global_basis, cell_center(c) + Vector3(0.0, solid_probe_heights.x + span * 0.5, 0.0))
		_solid[i] = 1 if not space.intersect_shape(q, 1).is_empty() else 0
		_ground.set_point_solid(c, _solid[i] != 0)

## Returns [frozen shade (PackedByteArray), variable cell indices (PackedInt32Array)];
## the caller decides where they go (live grid in setup(), tool copy for LevelSolver).
func _build_variable_mask(az_min: float, az_max: float, el_min: float, el_max: float) -> Array:
	var space := get_world_3d().direct_space_state
	var n := cell_count()
	var lit_seen := PackedByteArray()
	var shade_seen := PackedByteArray()
	lit_seen.resize(n)
	shade_seen.resize(n)
	var samples := maxi(2, mask_samples)
	var el_samples := maxi(1, mask_elevation_samples)
	for s in samples * el_samples:
		@warning_ignore("integer_division")
		var az := lerpf(az_min, az_max, float(s % samples) / float(samples - 1))
		@warning_ignore("integer_division")
		var el := el_min if el_samples == 1 else lerpf(el_min, el_max, float(s / samples) / float(el_samples - 1))
		var dir := SunRig.direction_from_angles(az, el)
		for i in n:
			if _solid[i] != 0:
				continue
			if _ray_shaded(space, i, dir):
				shade_seen[i] = 1
			else:
				lit_seen[i] = 1
	var base := PackedByteArray()
	base.resize(n)
	var variable := PackedByteArray()
	variable.resize(n)
	for i in n:
		if _solid[i] == 0 and lit_seen[i] != 0 and shade_seen[i] != 0:
			variable[i] = 1
		base[i] = 1 if shade_seen[i] != 0 and lit_seen[i] == 0 else 0
	# Dilate by one cell: shade edges between samples may sit next to a variable cell.
	var cells := PackedInt32Array()
	for i in n:
		if _solid[i] != 0:
			continue
		@warning_ignore("integer_division")
		var c := Vector2i(i % cols, i / cols)
		var take := false
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var nb := c + Vector2i(dx, dy)
				if in_bounds(nb) and variable[index_of(nb)] != 0:
					take = true
		if take:
			cells.append(i)
	return [base, cells]

func variable_cell_count() -> int:
	return _variable.size()

# ── Pathfinding ───────────────────────────────────────────────────────────

const _DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

## Neighbours of a walkable cell: [cell, cost, is_hop] triples.
func _neighbours(c: Vector2i, walkable: Callable, include_hops: bool = true) -> Array:
	var out := []
	for d in _DIRS:
		var n := c + d
		if not walkable.call(n):
			continue
		if d.x != 0 and d.y != 0 and (not walkable.call(c + Vector2i(d.x, 0)) or not walkable.call(c + Vector2i(0, d.y))):
			continue   # no corner cutting past sunlight / walls
		out.append([n, d.length(), false])
	if include_hops and _hop_cells >= 2:
		for d in _DIRS:
			for k in range(2, _hop_cells + 1):
				var n := c + d * k
				if not in_bounds(n):
					break
				var blocked := false
				for m in range(1, k):
					if is_solid(c + d * m):
						blocked = true
						break
				if blocked:
					break
				if walkable.call(n) and not walkable.call(c + d):
					if (d * k).length() * cell_size <= max_hop_distance + 0.001:
						out.append([n, (d * k).length() + hop_penalty, true])
					break
	return out

## A* from `from` to `to` over walkable cells (+ hops). Returns
## {"cells": Array[Vector2i], "hops": Array[bool]} (hops[i] = the step INTO cells[i]
## is a hop), or an empty Dictionary when unreachable.
func find_path(from: Vector2i, to: Vector2i, include_hops: bool = true) -> Dictionary:
	if not is_walkable(from) or not is_walkable(to):
		return {}
	if not include_hops:
		return _find_walk_path(from, to)
	var n := cell_count()
	var g := PackedFloat32Array()
	g.resize(n)
	g.fill(1.0e9)
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var via_hop := PackedByteArray()
	via_hop.resize(n)
	var closed := PackedByteArray()
	closed.resize(n)
	var heap_f := PackedFloat32Array()
	var heap_i := PackedInt32Array()
	var start := index_of(from)
	var goal := index_of(to)
	g[start] = 0.0
	_heap_push(heap_f, heap_i, Vector2(from - to).length(), start)
	while heap_i.size() > 0:
		var cur := _heap_pop(heap_f, heap_i)
		if closed[cur] != 0:
			continue
		if cur == goal:
			break
		closed[cur] = 1
		# _neighbours(c, is_walkable, true) inlined on the packed arrays, same order and costs
		# (walk moves, then hops): a Callable per neighbour made a tap cost 12-20 ms on desktop.
		var cx := cur % cols
		@warning_ignore("integer_division")
		var cy := cur / cols
		for k in 8:
			var nx := cx + _DX[k]
			var ny := cy + _DY[k]
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var ni := ny * cols + nx
			if _shaded[ni] == 0 or _solid[ni] != 0:
				continue
			if k >= 4:
				var ai := cy * cols + nx
				var bi := ny * cols + cx
				if _shaded[ai] == 0 or _solid[ai] != 0 or _shaded[bi] == 0 or _solid[bi] != 0:
					continue   # no corner cutting past sunlight / walls
			_relax(cur, ni, nx, ny, Vector2i(_DX[k], _DY[k]).length(), false, to, g, parent, via_hop, closed, heap_f, heap_i)
		if _hop_cells < 2:
			continue
		for k in 8:
			var dx := _DX[k]
			var dy := _DY[k]
			var fx := cx + dx
			var fy := cy + dy
			var first_open := fx >= 0 and fy >= 0 and fx < cols and fy < rows 				and _shaded[fy * cols + fx] != 0 and _solid[fy * cols + fx] == 0
			for m in range(2, _hop_cells + 1):
				var hx := cx + dx * m
				var hy := cy + dy * m
				if hx < 0 or hy < 0 or hx >= cols or hy >= rows:
					break
				var blocked := false
				for j in range(1, m):
					if _solid[(cy + dy * j) * cols + cx + dx * j] != 0:
						blocked = true
						break
				if blocked:
					break
				var hi := hy * cols + hx
				if _shaded[hi] != 0 and _solid[hi] == 0 and not first_open:
					var hop_len := Vector2i(dx * m, dy * m).length()
					if hop_len * cell_size <= max_hop_distance + 0.001:
						_relax(cur, hi, hx, hy, hop_len + hop_penalty, true, to, g, parent, via_hop, closed, heap_f, heap_i)
					break
	if parent[goal] < 0 and goal != start:
		return {}
	var cells: Array[Vector2i] = []
	var hops: Array[bool] = []
	var i := goal
	while i != start:
		cells.push_front(Vector2i(i % cols, i / cols))
		hops.push_front(via_hop[i] != 0)
		i = parent[i]
	return {"cells": cells, "hops": hops}

const _DX: PackedInt32Array = [1, -1, 0, 0, 1, 1, -1, -1]
const _DY: PackedInt32Array = [0, 0, 1, -1, 1, -1, 1, -1]

func _relax(cur: int, ni: int, nx: int, ny: int, cost: float, hop: bool, to: Vector2i, g: PackedFloat32Array,
		parent: PackedInt32Array, via_hop: PackedByteArray, closed: PackedByteArray,
		heap_f: PackedFloat32Array, heap_i: PackedInt32Array) -> void:
	if closed[ni] != 0:
		return
	var ng: float = g[cur] + cost
	if ng < g[ni]:
		g[ni] = ng
		parent[ni] = cur
		via_hop[ni] = 1 if hop else 0
		_heap_push(heap_f, heap_i, ng + Vector2(nx - to.x, ny - to.y).length(), ni)

## Walking-only A* (drag-to-move re-paths ~12×/s): same moves and costs as find_path
## without hops, but with the neighbour test inlined on the packed arrays and an
## octile heuristic, so long paths stay cheap on mobile.
func _find_walk_path(from: Vector2i, to: Vector2i) -> Dictionary:
	var n := cell_count()
	var g := PackedFloat32Array()
	g.resize(n)
	g.fill(1.0e9)
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var closed := PackedByteArray()
	closed.resize(n)
	var heap_f := PackedFloat32Array()
	var heap_i := PackedInt32Array()
	var start := index_of(from)
	var goal := index_of(to)
	g[start] = 0.0
	_heap_push(heap_f, heap_i, _octile(from.x - to.x, from.y - to.y), start)
	while heap_i.size() > 0:
		var cur := _heap_pop(heap_f, heap_i)
		if closed[cur] != 0:
			continue
		if cur == goal:
			break
		closed[cur] = 1
		var cx := cur % cols
		@warning_ignore("integer_division")
		var cy := cur / cols
		var gc := g[cur]
		for k in 8:
			var nx := cx + _DX[k]
			var ny := cy + _DY[k]
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var ni := ny * cols + nx
			if closed[ni] != 0 or _shaded[ni] == 0 or _solid[ni] != 0:
				continue
			if k >= 4:
				var a := cy * cols + nx
				var b := ny * cols + cx
				if _shaded[a] == 0 or _solid[a] != 0 or _shaded[b] == 0 or _solid[b] != 0:
					continue   # no corner cutting past sunlight / walls
			var ng := gc + (1.4142136 if k >= 4 else 1.0)
			if ng < g[ni]:
				g[ni] = ng
				parent[ni] = cur
				_heap_push(heap_f, heap_i, ng + _octile(nx - to.x, ny - to.y), ni)
	if parent[goal] < 0 and goal != start:
		return {}
	var cells: Array[Vector2i] = []
	var hops: Array[bool] = []
	var i := goal
	while i != start:
		@warning_ignore("integer_division")
		cells.push_front(Vector2i(i % cols, i / cols))
		hops.push_front(false)
		i = parent[i]
	return {"cells": cells, "hops": hops}

## The guards' route: same moves as walking, but only walls block (sunlight is ignored). Off-grid or
## solid ends snap to the nearest open cell. Returns the cells after `from`, or an empty array when
## there is no route. The engine's own search: the one in script froze a chase for 84 ms on a PC.
func find_ground_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	from = _nearest_open(from)
	to = _nearest_open(to)
	if not in_bounds(from) or not in_bounds(to):
		return []
	return _ground.get_id_path(from, to).slice(1)

## Nearest in-bounds, non-solid cell to c (clamped onto the grid first), within 3 cells.
func _nearest_open(c: Vector2i) -> Vector2i:
	c = Vector2i(clampi(c.x, 0, cols - 1), clampi(c.y, 0, rows - 1))
	if not is_solid(c):
		return c
	for r in range(1, 4):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var nb := c + Vector2i(dx, dy)
				if in_bounds(nb) and not is_solid(nb):
					return nb
	return Vector2i(-1, -1)

static func _octile(dx: int, dy: int) -> float:
	var ax := absi(dx)
	var ay := absi(dy)
	return float(maxi(ax, ay)) + 0.4142136 * float(mini(ax, ay))

## Tests whether a straight line from `from_world` to `to_world`, widened by `radius`,
## stays entirely inside walkable cells (shaded and not solid).
func is_line_walkable(from_world: Vector3, to_world: Vector3, radius: float = 0.15) -> bool:
	var v := to_world - from_world
	v.y = 0.0
	var dist := v.length()
	if dist < 0.001:
		return is_walkable(cell_at(from_world))
	var dir := v / dist
	var norm := Vector3(-dir.z, 0.0, dir.x)
	var step := cell_size * 0.4
	var steps := int(ceil(dist / step))
	var actual_step := dist / float(maxi(1, steps))

	var offsets: Array[float] = [0.0]
	if radius > 0.01:
		offsets.append(radius)
		offsets.append(-radius)
		if radius > 0.1:
			offsets.append(radius * 0.5)
			offsets.append(-radius * 0.5)

	for s in range(steps + 1):
		var p := from_world + dir * (s * actual_step)
		var r_scale := 0.4 if (s == 0 or s == steps) else 1.0
		for off in offsets:
			var sp := p + norm * (off * r_scale)
			var c := cell_at(sp)
			if not is_walkable(c):
				return false
	return true

## Smooths a cell path using line-of-sight (string pulling), preserving hops.
## Returns {"points": PackedVector3Array, "hops": Array[bool]}
func smooth_path(start_world: Vector3, cells: Array[Vector2i], hops: Array[bool], agent_radius: float = -1.0) -> Dictionary:
	if cells.is_empty():
		return {"points": PackedVector3Array(), "hops": []}
	var r := path_smoothing_radius if agent_radius < 0.0 else agent_radius

	var raw_pts: PackedVector3Array = PackedVector3Array()
	raw_pts.append(start_world)
	for c in cells:
		raw_pts.append(cell_center(c))

	var raw_hops: Array[bool] = [false]
	for h in hops:
		raw_hops.append(h)

	var out_pts: PackedVector3Array = PackedVector3Array()
	var out_hops: Array[bool] = []

	var n := raw_pts.size()
	var i := 0
	while i < n - 1:
		if raw_hops[i + 1]:
			out_pts.append(raw_pts[i + 1])
			out_hops.append(true)
			i += 1
			continue

		var seg_end := i + 1
		while seg_end < n - 1 and not raw_hops[seg_end + 1]:
			seg_end += 1

		var farthest := i + 1
		for j in range(seg_end, i, -1):
			if j == i + 1:
				farthest = j
				break
			if is_line_walkable(raw_pts[i], raw_pts[j], r):
				farthest = j
				break

		out_pts.append(raw_pts[farthest])
		out_hops.append(false)
		i = farthest

	return {"points": out_pts, "hops": out_hops}

## Connected-region labels for an arbitrary walkable mask (walking + hops unless
## include_hops is false). Returns one label per cell (-1 = not walkable). Same moves as
## _neighbours(), inlined on the packed arrays: LevelSolver labels ~1400 sun angles.
func label_regions(mask: PackedByteArray, include_hops: bool = true) -> PackedInt32Array:
	var labels := PackedInt32Array()
	labels.resize(cell_count())
	labels.fill(-1)
	var next_label := 0
	for i0 in cell_count():
		if mask[i0] != 0 and labels[i0] < 0:
			_flood(mask, i0, labels, next_label, include_hops)
			next_label += 1
	return labels

## Marks every cell reachable from i0 (walking + hops) with `label`. The moves are exactly
## _neighbours(), inlined on packed arrays: no Callable or per-cell allocation, because the
## game runs this after every shade pass (~10 times a second while the sun moves).
func _flood(mask: PackedByteArray, i0: int, labels: PackedInt32Array, label: int, include_hops: bool) -> void:
	var hop_cells := _hop_cells if include_hops else 0
	var max_hop_sq := (max_hop_distance + 0.001) * (max_hop_distance + 0.001) / (cell_size * cell_size)
	var stack := PackedInt32Array([i0])
	labels[i0] = label
	while stack.size() > 0:
		var cur := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var cx := cur % cols
		@warning_ignore("integer_division")
		var cy := cur / cols
		for k in 8:
			var dx := _DX[k]
			var dy := _DY[k]
			var nx := cx + dx
			var ny := cy + dy
			var first_open := nx >= 0 and ny >= 0 and nx < cols and ny < rows and mask[ny * cols + nx] != 0
			var near_ok := first_open
			if near_ok and k >= 4 and (mask[cy * cols + nx] == 0 or mask[ny * cols + cx] == 0):
				near_ok = false   # no corner cutting
			if near_ok:
				var ni := ny * cols + nx
				if labels[ni] < 0:
					labels[ni] = label
					stack.append(ni)
			if hop_cells < 2:
				continue
			for m in range(2, hop_cells + 1):
				var hx := cx + dx * m
				var hy := cy + dy * m
				if hx < 0 or hy < 0 or hx >= cols or hy >= rows:
					break
				var blocked := false
				for j in range(1, m):
					if _solid[(cy + dy * j) * cols + cx + dx * j] != 0:
						blocked = true
						break
				if blocked:
					break
				var hi := hy * cols + hx
				if mask[hi] != 0 and not first_open:
					if float(dx * dx + dy * dy) * m * m <= max_hop_sq and labels[hi] < 0:
						labels[hi] = label
						stack.append(hi)
					break

## Region label of every cell for the CURRENT shade, walking only (no hops); -1 = not
## walkable. Cached until the next shade pass, so drag-to-move can query it every repath.
func walk_labels() -> PackedInt32Array:
	if _walk_labels.is_empty() and cols > 0:
		var mask := PackedByteArray()
		mask.resize(cell_count())
		for i in cell_count():
			mask[i] = 1 if _shaded[i] != 0 and _solid[i] == 0 else 0
		_walk_labels = label_regions(mask, false)
	return _walk_labels

## Like walk_labels(), but only cells within `radius` of `center` are labelled (the rest -1):
## the move stick only ever looks a few metres around Dracula, and a whole-grid relabel after
## every moving-shade flip (villagers, ~10 times a second) cost 25-65 ms frames on a phone.
## The window is re-centred in steps of a quarter radius and cached per shade version, so a
## walking Dracula re-labels a ~1.7k-cell window a few times a second at most. Same rules as
## walk_labels: walking moves, no corner cutting, no hops.
func walk_labels_near(center: Vector2i, radius: int = 20) -> PackedInt32Array:
	@warning_ignore("integer_division")
	var step := maxi(1, radius / 4)
	@warning_ignore("integer_division")
	var c := Vector2i(center.x / step * step, center.y / step * step)
	var key := Vector4i(c.x, c.y, radius, shade_version)
	if key == _near_key and _near_labels.size() == cell_count():
		return _near_labels
	_near_key = key
	if _near_labels.size() != cell_count():
		_near_labels.resize(cell_count())
	_near_labels.fill(-1)
	var x0 := maxi(0, c.x - radius)
	var y0 := maxi(0, c.y - radius)
	var x1 := mini(cols - 1, c.x + radius)
	var y1 := mini(rows - 1, c.y + radius)
	# Row by row: the engine's own search finds the stretches of open cells, and each joins the ones it touches in the row
	# above. (Diagonals never join anything new: such a step needs both cells beside it open.) Flooding cell by cell
	# took up to 4 ms on a PC, several times a second while he walks.
	var first := PackedInt32Array()   # per stretch: its first cell, the cell after its last, an earlier stretch it touches
	var after := PackedInt32Array()
	var joins := PackedInt32Array()
	var above := 0                    # the first stretch of the row above
	for y in range(y0, y1 + 1):
		var row_end := y * cols + x1 + 1
		var here := first.size()
		var from := _open.find(1, y * cols + x0)
		while from >= 0 and from < row_end:
			var to := _open.find(0, from)
			if to < 0 or to > row_end:
				to = row_end
			var root := first.size()
			first.append(from)
			after.append(to)
			joins.append(root)
			for k in range(above, here):
				if first[k] + cols < to and after[k] + cols > from:
					var other := k
					while joins[other] != other:
						other = joins[other]
					joins[maxi(root, other)] = mini(root, other)
					root = mini(root, other)
			from = _open.find(1, to)
		above = here
	var label := PackedInt32Array()
	var regions := 0
	for k in first.size():
		if joins[k] == k:
			label.append(regions)
			regions += 1
		else:
			label.append(label[joins[k]])
		for i in range(first[k], after[k]):
			_near_labels[i] = label[k]
	return _near_labels

## Lit, open neighbours of a cell (0..8; out of bounds counts as lit). A shaded cell with
## lit neighbours sits on the shadow edge, where Dracula's footprint can catch sun.
func lit_neighbours(c: Vector2i) -> int:
	var n := 0
	for d in _DIRS:
		var m := c + d
		if not in_bounds(m) or (_shaded[index_of(m)] == 0 and _solid[index_of(m)] == 0):
			n += 1
	return n

## The best cell with region label `label` for a `target` that may be out of bounds, lit,
## solid or in another region. Square rings grow until no nearer cell is possible. (-1, -1) if none.
func nearest_with_label(target: Vector2i, labels: PackedInt32Array, label: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	if label < 0:
		return best
	var best_cost := INF
	for r in cols + rows:
		if float(r) > best_cost:
			break
		for j in maxi(1, 8 * r):   # once round the ring: its first and last row, then its two sides
			@warning_ignore("integer_division")
			var x := j / 2 - r
			var y := -r if j % 2 == 0 else r
			if x > r:
				y = x - 2 * r
				x = -r if j % 2 == 0 else r
			var n := Vector2i(target.x + x, target.y + y)
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or labels[n.y * cols + n.x] != label:
				continue
			var cost := Vector2(x, y).length()
			if cost >= best_cost:
				continue
			best = n
			best_cost = cost
	return best

## Flood fill of every cell reachable from `from` (walking + hops).
## Returns a byte mask (1 = reachable).
func region_from(from: Vector2i) -> PackedByteArray:
	return region_over(_open, from)

## A copy of the cells he can stand on now, for region_over() on a second thread while the shade here goes on changing.
func open_cells() -> PackedByteArray:
	return _open.duplicate()

func region_over(open: PackedByteArray, from: Vector2i) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(cell_count())
	if not in_bounds(from) or open[index_of(from)] == 0:
		return mask
	var labels := PackedInt32Array()
	labels.resize(cell_count())
	labels.fill(-1)
	_flood(open, index_of(from), labels, 0, true)
	for i in cell_count():
		mask[i] = 1 if labels[i] == 0 else 0
	return mask

static func _heap_push(f: PackedFloat32Array, ids: PackedInt32Array, pri: float, id: int) -> void:
	f.append(pri)
	ids.append(id)
	var i := f.size() - 1
	while i > 0:
		@warning_ignore("integer_division")
		var p := (i - 1) / 2
		if f[p] <= f[i]:
			break
		var tf := f[p]
		f[p] = f[i]
		f[i] = tf
		var ti := ids[p]
		ids[p] = ids[i]
		ids[i] = ti
		i = p

static func _heap_pop(f: PackedFloat32Array, ids: PackedInt32Array) -> int:
	var top := ids[0]
	var last := f.size() - 1
	f[0] = f[last]
	ids[0] = ids[last]
	f.resize(last)
	ids.resize(last)
	var i := 0
	while true:
		var l := 2 * i + 1
		var r := l + 1
		var m := i
		if l < last and f[l] < f[m]:
			m = l
		if r < last and f[r] < f[m]:
			m = r
		if m == i:
			break
		var tf := f[m]
		f[m] = f[i]
		f[i] = tf
		var ti := ids[m]
		ids[m] = ids[i]
		ids[i] = ti
		i = m
	return top

class_name SkyLife
extends Control

## The sky behind Home's planet: the moon and a few animals. Drawn behind the Globe, so the
## bats fly round behind it.
## - Moon: always full (one static picture). Scrolling the road moves it left to right
##   off the screen and round again (MOON_LAPS, whole laps); it lights the planet from where it is.
## - Bats circle the planet; a crow crosses the sky now and then. Wings flap through eight
##   static frames (tools/make_globe_art.py).

const SYNODIC_DAYS := 29.530588
const NEW_MOON_UNIX := 947182440.0    # 2000-01-06 18:14 UTC, a known new moon
const MOON := preload("res://game/assets/sprites/single/ui/globe_art/moon.png")   # always full
const BAT := [preload("res://game/assets/sprites/single/ui/globe/bat_0.png"), preload("res://game/assets/sprites/single/ui/globe/bat_1.png"), preload("res://game/assets/sprites/single/ui/globe/bat_2.png"), preload("res://game/assets/sprites/single/ui/globe/bat_3.png"), preload("res://game/assets/sprites/single/ui/globe/bat_4.png"), preload("res://game/assets/sprites/single/ui/globe/bat_5.png"), preload("res://game/assets/sprites/single/ui/globe/bat_6.png"), preload("res://game/assets/sprites/single/ui/globe/bat_7.png")]
const CROW := [preload("res://game/assets/sprites/single/ui/globe/crow_0.png"), preload("res://game/assets/sprites/single/ui/globe/crow_1.png"), preload("res://game/assets/sprites/single/ui/globe/crow_2.png"), preload("res://game/assets/sprites/single/ui/globe/crow_3.png"), preload("res://game/assets/sprites/single/ui/globe/crow_4.png"), preload("res://game/assets/sprites/single/ui/globe/crow_5.png"), preload("res://game/assets/sprites/single/ui/globe/crow_6.png"), preload("res://game/assets/sprites/single/ui/globe/crow_7.png")]
const MOON_SCALE := 1.2
const MOON_HEIGHT := Vector2(0.07, 0.145)   # its height above the planet's horizon, share of the screen height: at the road's two ends, at the top of its arc (so it keeps its place beside the castle on every screen)
const MOON_LAPS := 2.0        # whole times round from the first level to the castle, so it starts and ends in the same spot
const MOON_START := 0.57      # where in its crossing it is at both ends of the road (0 = off the left edge): top right, behind the castle
const STARLIGHT := Vector3(0.0, 0.45, 0.9)   # light with the moon gone: from the front, a little above
const MOON_LIGHT_EASE := 0.6  # the moon's light fully takes over this far up its arc
const MOON_OFF := 0.2         # how far past the screen's sides it rises and sets, share of the width
const BAT_COUNT := 3
const CROW_EVERY := Vector2(7.0, 14.0)   # seconds between crows

@onready var _globe: GlobeMap = %Globe

var _moon: TextureRect
var _bats: Array[Dictionary] = []    # {node, angle, speed, tilt, flap}
var _crow: Dictionary = {}           # {node, dir, speed, flap}; node hidden between crossings
var _crow_wait: float = 3.0
var _moon_timer: float = 0.0
var _moon_hour: float = 0.0     # hours from the moon's highest point, from the clock

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moon = _sprite(MOON, MOON_SCALE)
	for i in BAT_COUNT:
		_bats.append({node = _sprite(BAT[0], randf_range(0.7, 1.0), 0.5), angle = randf() * TAU,
			speed = randf_range(0.35, 0.6) * (1 if i % 2 == 0 else -1), tilt = randf_range(0.25, 0.5), flap = randf()})
	_crow = {node = _sprite(CROW[0], 0.9, 0.5), dir = 1.0, speed = 0.0, flap = 0.0}
	_crow.node.visible = false
	_place_moon.call_deferred()   # after the Globe is ready and laid out

## drawn: the size it is shown at, as a share of the file's (bats and crows are painted at twice it).
func _sprite(tex: Texture2D, s: float, drawn: float = 1.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = tex.get_size() * drawn
	t.pivot_offset = t.size * 0.5
	t.scale = Vector2(s, s)
	add_child(t)
	return t

## Moon age in days since the last new moon, from the device clock.
static func moon_age(unix: float) -> float:
	return fposmod((unix - NEW_MOON_UNIX) / 86400.0, SYNODIC_DAYS)

## Hours from the moon's highest point (negative: still rising). The moon transits about 12:00
## plus 24 h * age / synodic month, local time.
static func moon_hour_angle(local_hour: float, age: float) -> float:
	var transit := 12.0 + 24.0 * age / SYNODIC_DAYS
	return fposmod(local_hour - transit + 12.0, 24.0) - 12.0

func _place_moon() -> void:
	var unix := Time.get_unix_time_from_system()
	var age := moon_age(unix)
	var t := Time.get_time_dict_from_system()
	var h := moon_hour_angle(t.hour + t.minute / 60.0, age)
	_moon_hour = h

## Moon on its sky arc. The clock sets the hour angle; spinning the planet turns the sky with it
## from the road's start to its end.
func _update_moon() -> void:
	# MOON_LAPS times along the road the moon rises off the left edge and sets off the right one.
	var progress := clampf(inverse_lerp(_globe._min_scroll(), _globe._max_scroll(), _globe.scroll), 0.0, 1.0)
	var lap := fposmod(progress * MOON_LAPS + MOON_START, 1.0)   # 0 off the left edge, 1 off the right
	var arc := sin(lap * PI)   # 0 at the edges, 1 overhead
	var at := Vector2(lerpf(-MOON_OFF, 1.0 + MOON_OFF, lap) * size.x, _globe.horizon_px() - size.y * lerpf(MOON_HEIGHT.x, MOON_HEIGHT.y, arc))
	_moon.position = at - _moon.pivot_offset
	var to_moon := at - _globe.globe_centre_px()
	# Near the screen's sides (where the moon wraps round) the light eases to plain starlight from
	# the front, so the lit side of the planet never jumps when the moon comes back on the left.
	var moonlight := Vector3(to_moon.x, -to_moon.y, size.x * 0.35).normalized()
	_globe.set_light(STARLIGHT.lerp(moonlight, smoothstep(0.0, MOON_LIGHT_EASE, arc)))

func _process(delta: float) -> void:
	_moon_timer += delta
	if _moon_timer > 30.0:   # the real moon moves slowly: a check every half minute is plenty
		_moon_timer = 0.0
		_place_moon()
	_update_moon()
	# The bats loop over the horizon, about as wide as the screen (the planet is much wider).
	var radius := size.x * 0.5
	var centre := Vector2(size.x * 0.5, _globe.horizon_px() + radius * 0.55)
	for bat in _bats:
		bat.angle += float(bat.speed) * delta
		var a: float = bat.angle
		# A tilted loop round the planet, a little wider than it; it passes behind the planet.
		var at := centre + Vector2(cos(a) * radius * 1.12, sin(a) * radius * float(bat.tilt) - radius * 0.55 + sin(a * 3.0) * 30.0)
		var node: TextureRect = bat.node
		node.flip_h = -sin(a) * float(bat.speed) < 0.0
		node.position = at - node.pivot_offset
		_flap(bat, node, BAT, 0.05, delta)
	var crow: TextureRect = _crow.node
	if not crow.visible:
		_crow_wait -= delta
		if _crow_wait <= 0.0:
			_crow.dir = 1.0 if randf() < 0.5 else -1.0
			_crow.speed = randf_range(150.0, 220.0)
			crow.flip_h = _crow.dir < 0.0
			crow.position = Vector2(-120.0 if _crow.dir > 0.0 else size.x + 20.0, randf_range(0.05, 0.3) * size.y)
			crow.visible = true
	else:
		crow.position.x += float(_crow.dir) * float(_crow.speed) * delta
		crow.position.y += sin(crow.position.x * 0.02) * 0.6
		_flap(_crow, crow, CROW, 0.07, delta)
		if crow.position.x < -160.0 or crow.position.x > size.x + 60.0:
			crow.visible = false
			_crow_wait = randf_range(CROW_EVERY.x, CROW_EVERY.y)

func _flap(who: Dictionary, node: TextureRect, frames: Array, every: float, delta: float) -> void:
	who.flap = float(who.flap) + delta
	if who.flap >= every:
		who.flap = 0.0
		node.texture = frames[(frames.find(node.texture) + 1) % frames.size()]

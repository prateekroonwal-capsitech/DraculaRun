class_name ExposureMeter
extends TextureProgressBar

## Sun-exposure ring around Dracula's portrait: fills clockwise as he stands in sunlight;
## full = he burns. Art is static (ring_under / ring_fill / ring_portrait SVGs); only the
## fill tint changes, gold when safe to red near burning. Set with Range.set_value (0..100).

@export var safe_color: Color = Color(1.0, 0.84, 0.52)
@export var burn_color: Color = Color(0.95, 0.12, 0.05)
## His face as he heats up: calm, then singed from singed_at, then burning from burning_at (0..100).
@export var calm_face: Texture2D = preload("res://game/assets/sprites/single/ui/map/ring_portrait.png")
@export var singed_face: Texture2D = preload("res://game/assets/sprites/single/ui/map/ring_portrait_singed.png")
@export var burning_face: Texture2D = preload("res://game/assets/sprites/single/ui/map/ring_portrait_burning.png")
@export var singed_at: float = 12.0
@export var burning_at: float = 55.0

func _ready() -> void:
	value_changed.connect(_on_value_changed)
	_on_value_changed(value)

func _on_value_changed(v: float) -> void:
	tint_progress = safe_color.lerp(burn_color, v / max_value)
	texture_over = burning_face if v >= burning_at else (singed_face if v >= singed_at else calm_face)

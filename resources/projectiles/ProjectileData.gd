class_name ProjectileData
extends Resource

## Static blueprint for a projectile type (read-only data).
## Runtime motion and collision state lives on the projectile node.


enum MotionStyle {
	STRAIGHT,
	## Flies to a ground point, then detonates (mortar).
	ARC_IMPACT,
}


# --- Identity ---

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var icon: Texture2D


# --- Combat ---

@export var damage: int = 5
@export var tags: Array[StringName] = []


# --- Motion & lifetime ---

@export var motion_style: MotionStyle = MotionStyle.STRAIGHT
@export var speed: float = 500.0
@export var lifetime: float = 2.0
@export var max_range: float = 0.0
@export var pierce_count: int = 1
## Mortar arc peak offset (pixels) for [constant MotionStyle.ARC_IMPACT].
@export var arc_height: float = 72.0
## AOE radius on impact (0 = single-target collision only).
@export var explode_radius: float = 0.0


# --- Status on hit ---

@export var apply_slow_factor: float = 0.0
@export var apply_slow_duration: float = 0.0


# --- Visuals ---

@export_group("Visuals")
@export var visual_texture: Texture2D
@export var visual_modulate: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var visual_scale: Vector2 = Vector2(1.0, 1.0)
@export var trail_color: Color = Color(0.55, 0.85, 1.0, 0.75)
@export var trail_width: float = 5.0
@export var hit_effect_type: StringName = HitEffect.TYPE_ENERGY_HIT
@export var explode_effect_type: StringName = HitEffect.TYPE_MORTAR_EXPLOSION

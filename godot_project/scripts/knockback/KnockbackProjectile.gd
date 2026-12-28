class_name KnockbackProjectile
extends Area2D

## Pixel projectile fired by the Pixelator gun.
## Checks hits against players in group "kb_players" (since players use collision_layer = 0 ghost mode)
## and stops against solid terrain on collision_layer = 1.

signal hit_player(
	shooter_id: String,
	victim: Node2D,
	frag_delta: float,
	power: float,
	shot_dir: Vector2,
	is_local_shot: bool
)

var shooter_id: String = ""
var shooter_color: Color = Color("#fde047")
var velocity: Vector2 = Vector2.ZERO
var power: float = 360.0
var frag_delta: float = 18.0
var lifetime: float = KnockbackConfig.PROJECTILE_LIFETIME
var is_local_shot: bool = false
var is_remote_visual: bool = false
var _alive: bool = true

@onready var sprite: Sprite2D = $Sprite2D

func setup(
	p_shooter_id: String,
	p_color: Color,
	p_origin: Vector2,
	p_velocity: Vector2,
	p_frag_delta: float,
	p_power: float,
	p_is_local_shot: bool,
	p_is_remote_visual: bool = false
) -> void:
	shooter_id = p_shooter_id
	shooter_color = p_color
	global_position = p_origin
	velocity = p_velocity
	frag_delta = p_frag_delta
	power = p_power
	is_local_shot = p_is_local_shot
	is_remote_visual = p_is_remote_visual
	rotation = velocity.angle()

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	if sprite != null:
		sprite.modulate = shooter_color.lerp(Color.WHITE, 0.35)

func _physics_process(delta: float) -> void:
	if not _alive:
		return
	lifetime -= delta
	if lifetime <= 0.0:
		_pop_and_free()
		return

	global_position += velocity * delta
	if KnockbackConfig.is_out_of_bounds(global_position):
		_pop_and_free()
		return

	# Check player hits manually because KnockbackPlayers are in Ghost Mode (collision_layer = 0)
	var hit_dist_sq: float = pow(KnockbackConfig.PROJECTILE_RADIUS + KnockbackConfig.PLAYER_HIT_RADIUS, 2.0)
	var players: Array[Node] = get_tree().get_nodes_in_group("kb_players")
	for node in players:
		var target := node as KnockbackPlayer
		if target == null or target.eliminated:
			continue
		if target.player_id == shooter_id:
			continue
		if target.invuln_timer > 0.0:
			continue
		var center: Vector2 = target.global_position + Vector2(0.0, -2.0)
		if global_position.distance_squared_to(center) <= hit_dist_sq:
			var dir: Vector2 = velocity.normalized()
			hit_player.emit(shooter_id, target, frag_delta, power, dir, is_local_shot)
			_pop_and_free()
			return

func _on_body_entered(_body: Node2D) -> void:
	if _alive:
		_pop_and_free()

func _pop_and_free() -> void:
	if not _alive:
		return
	_alive = false
	queue_free()

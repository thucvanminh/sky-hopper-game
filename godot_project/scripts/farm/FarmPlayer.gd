class_name FarmPlayer
extends CharacterBody2D

## Top-down 8-directional farmer mascot for Farmchain Co-op.

signal interact_pressed()

const FarmDataRef = preload("res://scripts/farm/FarmData.gd")

const MOVE_SPEED: float = 240.0

var facing: int = 1
var anim_frame: int = 0
var sq_x: float = 1.0
var sq_y: float = 1.0
var input_enabled: bool = true

var _sprite: Sprite2D
var _shadow: Node2D
var _name_label: Label
var _anim_time: float = 0.0
var _base_sprite_scale: float = 0.42
var _bounce_tween: Tween

func _ready() -> void:
	# Ghost mode: players pass cleanly through each other
	collision_layer = 0
	collision_mask = 0

	_shadow = Node2D.new()
	_shadow.position = Vector2(0.0, 18.0)
	_shadow.draw.connect(_draw_shadow)
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.hframes = 6
	_sprite.frame = 0
	_sprite.position = Vector2(0.0, -4.0)
	_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
	add_child(_sprite)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.position = Vector2(-60.0, -48.0)
	_name_label.size = Vector2(120.0, 20.0)
	_name_label.add_theme_font_size_override("font_size", 13)
	_name_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.96))
	_name_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.04, 0.95))
	_name_label.add_theme_constant_override("outline_size", 4)
	add_child(_name_label)

	refresh_profile()

func _draw_shadow() -> void:
	_shadow.draw_circle(Vector2.ZERO, 15.0, Color(0.08, 0.14, 0.06, 0.28))

func refresh_profile() -> void:
	if _sprite:
		_sprite.texture = GameState.get_character_texture(GameState.color_index)
	if _name_label:
		_name_label.text = GameState.player_name
		_name_label.add_theme_color_override("font_color", GameState.get_color(GameState.color_index).lightened(0.45))

func play_action_hop() -> void:
	if _bounce_tween and _bounce_tween.is_running():
		_bounce_tween.kill()
	sq_x = 1.18
	sq_y = 0.82
	_bounce_tween = create_tween()
	_bounce_tween.set_trans(Tween.TRANS_BACK)
	_bounce_tween.set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_property(self, "sq_x", 1.0, 0.22)
	_bounce_tween.parallel().tween_property(self, "sq_y", 1.0, 0.22)

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if GameState.is_learn_mode() and GameState.is_answering_quiz:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
			interact_pressed.emit()

func _physics_process(delta: float) -> void:
	var learn_mode: bool = GameState.is_learn_mode()
	var blocked: bool = learn_mode and (GameState.is_answering_quiz or not GameState.has_energy())

	var dir: Vector2 = Vector2.ZERO
	if input_enabled and not blocked:
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			dir.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			dir.x += 1.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			dir.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			dir.y += 1.0

	if dir.length_squared() > 0.0:
		if learn_mode:
			GameState.consume_energy(GameState.ENERGY_COST_MOVE_PER_SEC * delta)
		dir = dir.normalized()
		if dir.x < -0.05:
			facing = -1
		elif dir.x > 0.05:
			facing = 1
		velocity = dir * MOVE_SPEED
		_anim_time += delta * 8.5
		anim_frame = 2 if (int(_anim_time) % 2 == 0) else 3
	else:
		velocity = Vector2.ZERO
		_anim_time += delta * 2.8
		anim_frame = 0 if (int(_anim_time) % 2 == 0) else 1

	position += velocity * delta
	position.x = clampf(position.x, FarmDataRef.PLAYER_BOUNDS_MIN.x, FarmDataRef.PLAYER_BOUNDS_MAX.x)
	position.y = clampf(position.y, FarmDataRef.PLAYER_BOUNDS_MIN.y, FarmDataRef.PLAYER_BOUNDS_MAX.y)

	_sprite.frame = anim_frame
	_sprite.flip_h = (facing < 0)
	var walk_bob: float = -absf(sin(_anim_time * 1.4)) * 3.0 if velocity.length_squared() > 1.0 else 0.0
	_sprite.position = Vector2(0.0, -4.0 + walk_bob)
	_sprite.scale = Vector2(_base_sprite_scale * sq_x, _base_sprite_scale * sq_y)

extends CharacterBody2D

# --- MOVEMENT SETTINGS ---
@export var speed: float = 300.0
@export var jump_force: float = -400.0
@export var gravity: float = 980.0
var facing_direction: Vector2 = Vector2.RIGHT

# --- COYOTE TIME & JUMP BUFFERING ---
@export var coyote_time: float = 0.15 
@export var jump_buffer_time: float = 0.1 
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var was_on_floor: bool = false

# --- SHOOTING & COMBAT ---
var projectile_scene = preload("res://projectile.tscn")
var can_shoot: bool = true
@export var shot_cost = -10 # How much power it takes to shoot

# --- INVINCIBILITY & FOCUS ---
var is_invincible: bool = false
var focus_mode: bool = false
@export var focus_drain: float = 10.0
var focus_time_scale: float = 0.5

# --- WIN / PROGRESSION ---
var is_winning: bool = false
@export var win_power_amount: float = 100.0 # Change this for each level's goal!

# --- NODES & AUDIO ---
@onready var sprite = $AnimatedSprite2D
@onready var shoot_timer = $ShootTimer
@onready var invincible_timer = $InvincibleTimer
var jump_sound: AudioStreamPlayer
var jump_sfx = preload("res://audio/sfx/jump.wav")

func _ready():
	add_to_group("Player")
	
	# Set up jump sound
	jump_sound = AudioStreamPlayer.new()
	jump_sound.stream = jump_sfx
	jump_sound.bus = "SFX"
	add_child(jump_sound)
	
	# Connect Timers
	shoot_timer.timeout.connect(_on_shoot_timer_timeout)
	invincible_timer.timeout.connect(_on_invincible_timer_timeout)
	
	# Connect to Global Death signal if it exists
	if Global.has_signal("player_died"):
		Global.player_died.connect(die)
	
	update_animation()

func _physics_process(delta):
	if is_winning: 
		velocity.x = 0 # Stop moving if we won
		return
	
	handle_focus_mode(delta)
	
	# 1. GRAVITY & COYOTE TIME
	if is_on_floor():
		coyote_timer = coyote_time
		was_on_floor = true
	else:
		velocity.y += gravity * delta
		if was_on_floor: was_on_floor = false
		coyote_timer -= delta
	
	# 2. JUMP BUFFERING
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer -= delta
	
	# 3. THE JUMP
	if jump_buffer_timer > 0 and coyote_timer > 0:
		velocity.y = jump_force
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		jump_sound.play()
	
	# 4. HORIZONTAL MOVEMENT
	var direction = Input.get_axis("move_left", "move_right")
	velocity.x = direction * speed
	
	# Flip sprite
	if direction > 0:
		sprite.flip_h = false
		facing_direction = Vector2.RIGHT
	elif direction < 0:
		sprite.flip_h = true
		facing_direction = Vector2.LEFT
	
	move_and_slide()
	
	# 5. ACTIONS
	if Input.is_action_just_pressed("shoot") and can_shoot:
		shoot()
	
	# 6. WIN CHECK
	# Check if we reached the required power to finish the level
	if Global.power >= win_power_amount and not is_winning:
		complete_level()
		
	update_animation()

func handle_focus_mode(delta):
	if Input.is_action_pressed("focus") and Global.power > 0:
		if not focus_mode:
			focus_mode = true
			Engine.time_scale = focus_time_scale
			sprite.modulate = Color(0.6, 0.8, 1, 1)
		var real_delta = delta / Engine.time_scale
		Global.add_power(-focus_drain * real_delta)
	else:
		if focus_mode:
			focus_mode = false
			Engine.time_scale = 1.0
			sprite.modulate = Color(1, 1, 1, 1)

func shoot():
	if Global.power < 10: return
	
	can_shoot = false
	shoot_timer.start()
	Global.add_power(shot_cost)
	
	var projectile = projectile_scene.instantiate()
	
	# SPAWN AT MUZZLE POSITION
	if has_node("Muzzle"):
		projectile.global_position = $Muzzle.global_position
	else:
		# Fallback if Muzzle is missing: spawn at center
		projectile.global_position = global_position - Vector2(0, 15)
		
	projectile.direction = facing_direction
	get_parent().add_child(projectile)

func take_damage(amount: float):
	if is_invincible: return
	
	Global.take_damage(amount)
	# Check if AudioManager is a Global script you have
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_damage()
	
	is_invincible = true
	invincible_timer.start()
	sprite.modulate = Color(1, 0.3, 0.3, 0.7)

func complete_level():
	is_winning = true
	print("Level Complete! Heading to Teen Cutscene...")
	
	Global.complete_level(Global.current_level)
	
	await get_tree().create_timer(1.0).timeout
	
	get_tree().change_scene_to_file("res://cutscenes/cutscene_teen1_postscene.tscn")

func die():
	print("Game Over!")
	Engine.time_scale = 0.5
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)
	
	await get_tree().create_timer(0.5).timeout
	Engine.time_scale = 1.0
	Global.reset_stats()
	get_tree().reload_current_scene()

func update_animation():
	if not is_on_floor():
		sprite.play("jump") 
	elif velocity.x != 0:
		sprite.play("walk")
	else:
		sprite.play("idle")

func _on_shoot_timer_timeout():
	can_shoot = true

func _on_invincible_timer_timeout():
	is_invincible = false
	sprite.modulate = Color(1, 1, 1, 1)

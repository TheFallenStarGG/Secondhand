extends CharacterBody3D

const SPEED := 4.5
const GRAVITY := 14.0
const JUMP_HEIGHT := 1.05
const MOUSE_SENSITIVITY := 0.0025
const TOUCH_SENSITIVITY := 0.005

var touch = null
var active := true
var load_weight := 0.0
var spawn := Vector3.ZERO
var camera: Camera3D

func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.85
	add_child(collider)
	camera = Camera3D.new()
	camera.position.y = 1.55
	camera.fov = 75
	camera.far = 200.0
	add_child(camera)
	if touch:
		touch.look.connect(_on_touch_look)

func _unhandled_input(event: InputEvent) -> void:
	if touch or not active:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseButton and event.pressed and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and captured:
		_turn(event.relative * MOUSE_SENSITIVITY)

func _on_touch_look(delta: Vector2) -> void:
	if active:
		_turn(delta * TOUCH_SENSITIVITY)

func _turn(amount: Vector2) -> void:
	rotation.y -= amount.x
	camera.rotation.x = clamp(camera.rotation.x - amount.y, -1.5, 1.5)

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	var jump := false
	if not active:
		pass
	elif touch:
		input = touch.move
		jump = touch.take_jump()
	else:
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		input = input.limit_length(1.0)
		jump = Input.is_physical_key_pressed(KEY_SPACE)
	var direction := basis * Vector3(input.x, 0, input.y)
	var speed: float = SPEED * lerp(1.0, 0.4, clamp(load_weight / 250.0, 0.0, 1.0))
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump:
		velocity.y = sqrt(2.0 * GRAVITY * JUMP_HEIGHT)
	move_and_slide()
	if position.y < -10.0:
		position = spawn
		velocity = Vector3.ZERO
